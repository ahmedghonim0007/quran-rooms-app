import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier, visibleForTesting;
import 'package:http/http.dart' as http;

import 'data.dart' show Track, kSurahsVowelled;
import 'main.dart' as app;
import 'player.dart' show PlayerState2;
import 'quran_text.dart' show arDigits;
import 'story_art.dart';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

/// The stories section: one episode of قصص الأنبياء, cut into the segments the
/// narration actually has, each one timed off the delivered waveform so the
/// screen follows the voice rather than a timer of its own.
enum StoryKind { narration, ayah, hadith, report }

StoryKind _kindOf(String s) {
  switch (s) {
    case 'ayah':
      return StoryKind.ayah;
    case 'hadith':
      return StoryKind.hadith;
    case 'report':
      return StoryKind.report;
    default:
      return StoryKind.narration;
  }
}

/// One stretch of the episode. An ayah stretch carries the ayahs being recited
/// and the moment the recitation stops before its silence, so the text can go
/// when the voice does.
class StorySegment {
  const StorySegment({
    required this.id,
    required this.kind,
    required this.label,
    required this.startMs,
    required this.endMs,
    required this.index,
    this.ayahEndHint,
    this.surah,
    this.ayahFrom,
    this.ayahTo,
    this.reciter,
    this.sources = const <String>[],
    this.prophets = const <String>[],
  });

  final String id;
  final StoryKind kind;
  final String label;
  final int startMs;
  final int endMs;
  final int index;

  /// The last moment of recitation before the silence that follows it.
  final int? ayahEndHint;
  final int? surah;
  final int? ayahFrom;
  final int? ayahTo;
  final String? reciter;
  final List<String> sources;
  final List<String> prophets;

  bool get isAyah => kind == StoryKind.ayah;
  Duration get start => Duration(milliseconds: startMs);
  Duration get end => Duration(milliseconds: endMs);
  Duration get voiceEnd => Duration(milliseconds: ayahEndHint ?? endMs);
}

/// A stretch of an episode where the narrator's own recitation sits, taken
/// from the manifest: where it starts, where it stops, and the ayahs it covers.
/// It is what the chosen reciter's voice replaces when the episode has no cut
/// map of its own.
class StoryRecitation {
  const StoryRecitation({
    required this.startMs,
    required this.endMs,
    required this.surah,
    required this.surahName,
    required this.ayahFrom,
    required this.ayahTo,
  });

  final int startMs;

  /// Exclusive: the narration is back at this moment, not at end_ms - 1.
  final int endMs;
  final int surah;
  final String surahName;
  final int ayahFrom;
  final int ayahTo;

  Duration get start => Duration(milliseconds: startMs);
  Duration get end => Duration(milliseconds: endMs);
}

/// A story in the list, and where its audio and its segment map live.
class Story {
  const Story({
    required this.id,
    required this.number,
    required this.title,
    required this.episode,
    required this.emblem,
    required this.audioUrl,
    this.audioMirror = '',
    this.audioCdn = '',
    required this.mapAsset,
    required this.durationMs,
    required this.prophets,
    required this.art,
    this.audioMd5 = '',
    this.recitations = const <StoryRecitation>[],
  });

  final String id;

  /// The episode's number in the seerah plan, so the list keeps the order the
  /// plan was written in even when some of the episodes are still missing.
  final int number;
  final String title;
  final String episode;

  /// The word the tile carries, in the drawn emblem: the prophet or the place
  /// the episode is about.
  final String emblem;
  final String audioUrl;

  /// The same file on the mirror host, built from the manifest's `mirror`
  /// base. Empty when no mirror is published.
  final String audioMirror;

  /// The same file through jsDelivr, which answers on networks where both the
  /// tag and the mirror are unreachable. Empty for a file the CDN refuses to
  /// carry, which is anything over twenty megabytes.
  final String audioCdn;
  final String mapAsset;
  final int durationMs;
  final List<String> prophets;

  /// The picture in the row's medallion: the place the episode is about.
  final StoryArt art;

  /// The md5 of the file as it stands on the tag, so a recording that is
  /// swapped for a corrected one is noticed instead of played half-cut.
  final String audioMd5;

  /// The recitation slots the episode carries, in order, when its map has been
  /// published with them.
  final List<StoryRecitation> recitations;

  /// Whether the episode can be played today. An episode is listed as soon as
  /// it is known, with its status, so the section shows what is coming and not
  /// only what is finished.
  bool get ready => audioUrl.isNotEmpty;

  Duration get length => Duration(milliseconds: durationMs);
}

/// How many stories screens are open right now. The Quran player's bar is kept
/// out of the stories section entirely: inside it, the only player is the
/// episode's own, with its repeat, shuffle and next.
final ValueNotifier<int> storiesOpen = ValueNotifier<int>(0);

/// An episode's segments, read once and shared.
class StoryScript {
  StoryScript(this.segments, {this.recitations = const <StorySegment>[]});

  final List<StorySegment> segments;

  /// The manifest's recitation slots, turned into segments. Empty when the
  /// episode has a cut map, because the map is the finer account of the same
  /// voice and the two must never both claim one stretch.
  final List<StorySegment> recitations;

  /// Every stretch the episode has, from whichever of the two sources it came.
  late final List<StorySegment> all = <StorySegment>[...segments, ...recitations]
    ..sort((a, b) => a.startMs.compareTo(b.startMs));

  static final Map<String, StoryScript> _cache = <String, StoryScript>{};

  static Future<StoryScript> load(Story story) async {
    final hit = _cache[story.id];
    if (hit != null) return hit;
    // An episode can be published before its segment map is cut: the voice
    // still plays and the row still opens, with nothing on the timeline.
    if (story.mapAsset.isEmpty) {
      return _cache[story.id] = StoryScript(const <StorySegment>[], recitations: _slotsOf(story));
    }
    final String raw;
    try {
      raw = await rootBundle.loadString(story.mapAsset);
    } catch (_) {
      return _cache[story.id] = StoryScript(const <StorySegment>[], recitations: _slotsOf(story));
    }
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final list = <StorySegment>[];
    for (final e in (m['segments'] as List<dynamic>)) {
      final s = e as Map<String, dynamic>;
      list.add(StorySegment(
        id: (s['id'] as String?) ?? '',
        kind: _kindOf((s['type'] as String?) ?? 'narration'),
        label: (s['label'] as String?) ?? '',
        startMs: (s['start_ms'] as num?)?.toInt() ?? 0,
        endMs: (s['end_ms'] as num?)?.toInt() ?? 0,
        index: (s['index'] as num?)?.toInt() ?? list.length,
        ayahEndHint: (s['ayah_end_hint'] as num?)?.toInt(),
        surah: (s['surah'] as num?)?.toInt(),
        ayahFrom: (s['ayah_from'] as num?)?.toInt(),
        ayahTo: (s['ayah_to'] as num?)?.toInt(),
        reciter: s['reciter'] as String?,
        sources: <String>[for (final x in (s['sources'] as List<dynamic>? ?? const <dynamic>[])) x.toString()],
        prophets: <String>[for (final x in (s['prophets'] as List<dynamic>? ?? const <dynamic>[])) x.toString()],
      ));
    }
    list.sort((a, b) => a.startMs.compareTo(b.startMs));
    // A map that was published empty is no map: the manifest's slots stand in.
    return _cache[story.id] =
        StoryScript(list, recitations: list.isEmpty ? _slotsOf(story) : const <StorySegment>[]);
  }

  /// The episode's recitation slots as segments, in the manifest's own order.
  static List<StorySegment> _slotsOf(Story story) => <StorySegment>[
        for (var i = 0; i < story.recitations.length; i++)
          StorySegment(
            id: '${story.id}-R$i',
            kind: StoryKind.ayah,
            label: _slotLabel(story.recitations[i]),
            startMs: story.recitations[i].startMs,
            endMs: story.recitations[i].endMs,
            index: i,
            // The recording's own recitation stops where the slot stops, so the
            // narration is back at exactly end_ms.
            ayahEndHint: story.recitations[i].endMs,
            surah: story.recitations[i].surah,
            ayahFrom: story.recitations[i].ayahFrom,
            ayahTo: story.recitations[i].ayahTo,
          ),
      ];

  static String _slotLabel(StoryRecitation r) {
    final name = r.surahName.isEmpty ? '' : r.surahName;
    final ayahs = r.ayahFrom == r.ayahTo ? '${r.ayahFrom}' : '${r.ayahFrom}–${r.ayahTo}';
    return name.isEmpty ? ayahs : '$name $ayahs';
  }

  /// The segment the voice is in at [at], found by the clock and never guessed.
  StorySegment? at(Duration at) {
    final ms = at.inMilliseconds;
    for (final s in all) {
      if (ms >= s.startMs && ms < s.endMs) return s;
    }
    return null;
  }

  StorySegment? next(StorySegment s) {
    final i = segments.indexOf(s);
    return i >= 0 && i + 1 < segments.length ? segments[i + 1] : null;
  }
}

/// 1796810 as 29:56.
String storyClock(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// The episode list as the app reads it.
///
/// The same small file ships inside the APK and sits in the repo: the bundled
/// copy is what a phone with no internet opens, and the repo copy wins the
/// moment it answers, so a finished episode goes out by uploading its audio to
/// the `audio-stories` release and adding one line to that file. No new build,
/// no code change.
/// Where each episode stopped, kept for the whole app.
///
/// One listener on the audio engine, not one per screen: the place goes on
/// being written while the list is closed and while the phone is in another
/// app, because the voice goes on playing in both. The home page reads it to
/// offer the episode back at the exact second it stopped.
class StoryPlaces {
  StoryPlaces._();

  static const String _prefix = 'story_at_';

  /// The episode the phone's player is on right now, if it is on one.
  static String? playing;

  static bool _on = false;
  static String? _wrote;
  static Duration _wroteAt = Duration.zero;
  static Future<SharedPreferences> get _p => SharedPreferences.getInstance();

  /// Starts the single listener. Called once, when the app comes up.
  static void start() {
    if (_on) return;
    _on = true;
    PlayerState2.onPosition = save;
  }

  /// The episode a track belongs to, by the file the manifest names.
  static Story? storyOf(String? url) {
    if (url == null || url.isEmpty) return null;
    for (final s in StoryFeed.episodes.value) {
      if (StoryFeed.sameAudio(s.audioUrl, url)) return s;
    }
    return null;
  }

  /// Where this episode stopped, as the phone remembers it.
  static Future<Duration> savedAt(String id) async {
    try {
      final p = await _p;
      return Duration(milliseconds: p.getInt('$_prefix$id') ?? 0);
    } catch (_) {
      return Duration.zero;
    }
  }

  /// Writes the place if the player is on an episode. Two seconds apart is
  /// enough for a card and costs one write, not one per position report.
  static void save(Track? track, Duration at) {
    final story = storyOf(track?.url);
    playing = story?.id;
    if (story == null) return;
    if (_wrote == story.id && (at - _wroteAt).abs() < const Duration(seconds: 2)) return;
    _wrote = story.id;
    _wroteAt = at;
    final ms = at.inMilliseconds;
    if (ms <= 0) return;
    _p
        .then((p) => p.setInt('$_prefix${story.id}', ms))
        .catchError((_) => false);
  }
}

/// jsDelivr carries a file up to twenty megabytes and refuses the rest, so the
/// one recording above that ceiling is named here and never offered to it.
const String kCdnBase = 'https://cdn.jsdelivr.net/gh/ahmedghonim0007/stories-audio@main/';
const Set<String> kCdnTooBig = <String>{'seerah-26.mp3'}; // 24,928,383 bytes

class StoryFeed {
  static const String bundled = 'assets/stories/episodes.json';
  static const String remote = 'https://raw.githubusercontent.com/ahmedghonim0007/quran-rooms-app/main/assets/stories/episodes.json';

  /// The same file through jsDelivr, for phones whose network does not reach
  /// raw.githubusercontent. The CDN keeps its own copy for a while, so this is
  /// a second chance, never the first.
  static const String remoteFallback = 'https://cdn.jsdelivr.net/gh/ahmedghonim0007/quran-rooms-app@main/assets/stories/episodes.json';

  /// The last manifest that actually came off the network, kept on the phone.
  /// A list that failed to refresh shows this instead of the copy the build
  /// happened to carry, so a phone that has been online once keeps every
  /// episode it has ever seen.
  static const String cacheKey = 'stories_manifest';
  static const String cacheAtKey = 'stories_manifest_at';

  /// What the list draws: the newest manifest the phone knows, at once.
  static final ValueNotifier<List<Story>> episodes = ValueNotifier<List<Story>>(const <Story>[]);

  /// True while what the list draws has not been confirmed against the repo on
  /// this run, so the screen can say it is catching up.
  static final ValueNotifier<bool> stale = ValueNotifier<bool>(false);

  static bool _started = false;

  /// How long to wait before trying the network again after a failure. The
  /// first waits are short: a phone that just got signal back should catch up
  /// while he is still looking at the list.
  static List<Duration> retryWaits = const <Duration>[
    Duration(seconds: 5),
    Duration(seconds: 20),
    Duration(minutes: 1),
    Duration(minutes: 3),
    Duration(minutes: 10),
  ];

  /// Overridable so a test can answer for the network.
  static Future<http.Response> Function(Uri url) fetch = _httpGet;

  static Future<http.Response> _httpGet(Uri url) =>
      http.get(url).timeout(const Duration(seconds: 8));

  /// Reads the phone's copy at once and the repo copy after it, in the
  /// background, so the list never waits on the network.
  static Future<void> load() async {
    if (_started) return;
    _started = true;
    final cached = await _readCached();
    final local = await _read(bundled);
    // Whichever the phone already holds and is longer wins the first draw: the
    // saved copy normally is, the build's copy is the floor.
    final first = cached.length >= local.length ? cached : local;
    if (first.isNotEmpty) episodes.value = first;
    stale.value = true;
    await _refresh(0);
  }

  /// Fetches the manifest, saves it, and keeps trying in the background when
  /// nothing lands, instead of settling for a list that may be short.
  static Future<void> _refresh(int attempt) async {
    final raw = await _download();
    if (raw != null) {
      final fresh = parse(raw);
      if (fresh.isNotEmpty) {
        episodes.value = fresh;
        stale.value = false;
        await _save(raw);
        return;
      }
    }
    stale.value = true;
    if (attempt >= retryWaits.length) return;
    Timer(retryWaits[attempt], () => _refresh(attempt + 1));
  }

  static Future<String?> _download() async {
    for (final url in <String>[remote, remoteFallback]) {
      try {
        final r = await fetch(Uri.parse(url));
        if (r.statusCode == 200 && r.bodyBytes.isNotEmpty) {
          return utf8.decode(r.bodyBytes);
        }
      } catch (_) {}
    }
    return null;
  }

  static Future<List<Story>> _read(String asset) async {
    try {
      return parse(await rootBundle.loadString(asset));
    } catch (_) {
      return const <Story>[];
    }
  }

  static Future<List<Story>> _readCached() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(cacheKey);
      if (raw == null || raw.isEmpty) return const <Story>[];
      return parse(raw);
    } catch (_) {
      return const <Story>[];
    }
  }

  static Future<void> _save(String raw) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(cacheKey, raw);
      await p.setInt(cacheAtKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  @visibleForTesting
  static void resetForTest() {
    _started = false;
    episodes.value = const <Story>[];
    stale.value = false;
    fetch = _httpGet;
    retryWaits = const <Duration>[];
  }

  /// One episode per line: number, title, length and file, nothing else.
  /// Two addresses name the same audio even when one carries the version
  /// suffix. Everything that asks "is this the episode I am on?" asks here.
  static bool sameAudio(String? a, String? b) {
    if (a == null || b == null || a.isEmpty || b.isEmpty) return false;
    return _bare(a) == _bare(b);
  }

  static String _bare(String url) {
    final q = url.indexOf('?');
    return q < 0 ? url : url.substring(0, q);
  }

  static List<Story> parse(String raw) {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final base = (m['base'] as String?) ?? '';
    final out = <Story>[];
    for (final e in (m['episodes'] as List<dynamic>? ?? const <dynamic>[])) {
      final j = e as Map<String, dynamic>;
      final file = (j['audio'] as String?) ?? '';
      final md5 = (j['audio_md5'] as String?) ?? '';
      final mirrorBase = (m['mirror'] as String?) ?? '';
      final bare = (j['audio_url'] as String?) ??
          (file.isEmpty ? '' : (file.startsWith('http') ? file : '$base$file'));
      // The file keeps its name across a re-master, so the URL carries the
      // hash: a replaced episode gets an address nothing in the network can
      // answer from an old copy, and an unchanged one keeps the one it had.
      final version = bare.isEmpty || md5.length < 8 || bare.contains('?')
          ? ''
          : '?v=${md5.substring(0, 8)}';
      final url = '$bare$version';
      final mirror = file.isEmpty || mirrorBase.isEmpty ? '' : '$mirrorBase$file$version';
      final cdn = file.isEmpty || kCdnTooBig.contains(file) ? '' : '$kCdnBase$file$version';
      out.add(Story(
        id: (j['id'] as String?) ?? '',
        number: (j['number'] as num?)?.toInt() ?? 0,
        title: (j['title'] as String?) ?? '',
        episode: (j['episode'] as String?) ?? '',
        emblem: (j['emblem'] as String?) ?? '',
        audioUrl: url,
        audioMirror: mirror,
        audioCdn: cdn,
        mapAsset: (j['map'] as String?) ?? '',
        durationMs: (j['duration_ms'] as num?)?.toInt() ?? 0,
        prophets: <String>[
          for (final x in (j['prophets'] as List<dynamic>? ?? const <dynamic>[])) x.toString(),
        ],
        art: (j['art'] as String?) == 'dunes' ? StoryArt.dunes : StoryArt.kaaba,
        audioMd5: md5,
        recitations: <StoryRecitation>[
          for (final x in (j['recitations'] as List<dynamic>? ?? const <dynamic>[]))
            StoryRecitation(
              startMs: ((x as Map<String, dynamic>)['start_ms'] as num?)?.toInt() ?? 0,
              endMs: (x['end_ms'] as num?)?.toInt() ?? 0,
              surah: (x['surah'] as num?)?.toInt() ?? 1,
              surahName: (x['surah_name'] as String?) ?? '',
              ayahFrom: (x['ayah_from'] as num?)?.toInt() ?? 1,
              ayahTo: (x['ayah_to'] as num?)?.toInt() ?? 1,
            ),
        ],
      ));
    }
    // The plan's own order, so a gap where an episode is still missing reads as
    // a gap and not as the next episode moving up.
    out.sort((a, b) => a.number.compareTo(b.number));
    return out;
  }
}
