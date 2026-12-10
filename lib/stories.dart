import 'dart:convert';

import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:http/http.dart' as http;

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

/// A reciter whose per-ayah recordings can be played for the ayahs inside a
/// story. Only the twelve whose folders carry the whole Quran are here: a
/// story can quote any ayah, so a partial folder has no place in this list.
class StoryReciter {
  const StoryReciter(this.name, this.folder);

  final String name;
  final String folder;

  String url(int surah, int ayah) =>
      'https://everyayah.com/data/$folder/${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';
}

/// The twelve, in the order he named them. The first is the default.
const List<StoryReciter> kStoryReciters = <StoryReciter>[
  StoryReciter('عبدالباسط عبدالصمد', 'Abdul_Basit_Murattal_192kbps'),
  StoryReciter('محمد صديق المنشاوي', 'Minshawy_Murattal_128kbps'),
  StoryReciter('محمود خليل الحصري', 'Husary_128kbps'),
  StoryReciter('محمود علي البنا', 'mahmoud_ali_al_banna_32kbps'),
  StoryReciter('ناصر القطامي', 'Nasser_Alqatami_128kbps'),
  StoryReciter('ياسر الدوسري', 'Yasser_Ad-Dussary_128kbps'),
  StoryReciter('سعد الغامدي', 'Ghamadi_40kbps'),
  StoryReciter('أحمد بن علي العجمي', 'Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net'),
  StoryReciter('ماهر المعيقلي', 'MaherAlMuaiqly128kbps'),
  StoryReciter('مشاري العفاسي', 'Alafasy_128kbps'),
  StoryReciter('عبدالرحمن السديس', 'Abdurrahmaan_As-Sudais_192kbps'),
  StoryReciter('سعود الشريم', 'Saood_ash-Shuraym_128kbps'),
];

/// The reciter he chose, kept for every story and every episode after this one.
class StoryVoice {
  static const String _key = 'story_reciter';

  static StoryReciter current = kStoryReciters.first;

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final folder = p.getString(_key);
      if (folder == null) return;
      for (final r in kStoryReciters) {
        if (r.folder == folder) current = r;
      }
    } catch (_) {}
  }

  static Future<void> pick(StoryReciter r) async {
    current = r;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, r.folder);
    } catch (_) {}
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
class StoryFeed {
  static const String bundled = 'assets/stories/episodes.json';
  static const String remote = 'https://raw.githubusercontent.com/ahmedghonim0007/quran-rooms-app/main/assets/stories/episodes.json';

  /// What the list draws: the bundled episodes first, then the fresh ones.
  static final ValueNotifier<List<Story>> episodes = ValueNotifier<List<Story>>(const <Story>[]);

  static bool _started = false;

  /// Reads the bundled copy at once and the repo copy after it, in the
  /// background, so the list never waits on the network.
  static Future<void> load() async {
    if (_started) return;
    _started = true;
    final local = await _read(bundled);
    if (local.isNotEmpty) episodes.value = local;
    final fresh = await _fetch(remote);
    if (fresh.isNotEmpty) episodes.value = fresh;
  }

  static Future<List<Story>> _read(String asset) async {
    try {
      return parse(await rootBundle.loadString(asset));
    } catch (_) {
      return const <Story>[];
    }
  }

  static Future<List<Story>> _fetch(String url) async {
    try {
      final r = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) return const <Story>[];
      return parse(utf8.decode(r.bodyBytes));
    } catch (_) {
      return const <Story>[];
    }
  }

  /// One episode per line: number, title, length and file, nothing else.
  static List<Story> parse(String raw) {
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final base = (m['base'] as String?) ?? '';
    final out = <Story>[];
    for (final e in (m['episodes'] as List<dynamic>? ?? const <dynamic>[])) {
      final j = e as Map<String, dynamic>;
      final file = (j['audio'] as String?) ?? '';
      final url = (j['audio_url'] as String?) ??
          (file.isEmpty ? '' : (file.startsWith('http') ? file : '$base$file'));
      out.add(Story(
        id: (j['id'] as String?) ?? '',
        number: (j['number'] as num?)?.toInt() ?? 0,
        title: (j['title'] as String?) ?? '',
        episode: (j['episode'] as String?) ?? '',
        emblem: (j['emblem'] as String?) ?? '',
        audioUrl: url,
        mapAsset: (j['map'] as String?) ?? '',
        durationMs: (j['duration_ms'] as num?)?.toInt() ?? 0,
        prophets: <String>[
          for (final x in (j['prophets'] as List<dynamic>? ?? const <dynamic>[])) x.toString(),
        ],
        art: (j['art'] as String?) == 'dunes' ? StoryArt.dunes : StoryArt.kaaba,
        audioMd5: (j['audio_md5'] as String?) ?? '',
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
