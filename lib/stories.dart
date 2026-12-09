import 'dart:convert';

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

/// A story in the list, and where its audio and its segment map live.
class Story {
  const Story({
    required this.id,
    required this.title,
    required this.episode,
    required this.emblem,
    required this.audioUrl,
    required this.mapAsset,
    required this.durationMs,
    required this.prophets,
    required this.art,
  });

  final String id;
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

  /// Whether the episode can be played today. An episode is listed as soon as
  /// it is known, with its status, so the section shows what is coming and not
  /// only what is finished.
  bool get ready => audioUrl.isNotEmpty && mapAsset.isNotEmpty;

  Duration get length => Duration(milliseconds: durationMs);
}

/// The episodes, in the order he asked for: the Prophet's life first, starting
/// with Muhammad ﷺ, then back through the prophets one by one down to Adam.
/// Every later episode drops into this list in its place; an episode with no
/// audio yet is still listed, marked as coming.
const List<Story> kStories = <Story>[
  Story(
    id: 'anbiya-01',
    title: 'جزيرة العرب قبل البعثة',
    episode: 'الحلقة الأولى',
    emblem: 'جزيرة العرب',
    audioUrl: 'https://github.com/ahmedghonim0007/quran-rooms-app/releases/download/audio-stories/story-anbiya-01-v6.mp3',
    mapAsset: 'assets/stories/anbiya-01.json',
    durationMs: 1796810,
    prophets: <String>['محمد ﷺ'],
    art: StoryArt.dunes,
  ),
  Story(
    id: 'anbiya-02',
    title: 'عام الفيل',
    episode: 'الحلقة الثانية',
    emblem: 'عام الفيل',
    audioUrl: '',
    mapAsset: '',
    durationMs: 0,
    prophets: <String>['محمد ﷺ'],
    art: StoryArt.kaaba,
  ),
];

/// An episode's segments, read once and shared.
class StoryScript {
  StoryScript(this.segments);

  final List<StorySegment> segments;

  static final Map<String, StoryScript> _cache = <String, StoryScript>{};

  static Future<StoryScript> load(Story story) async {
    final hit = _cache[story.id];
    if (hit != null) return hit;
    final raw = await rootBundle.loadString(story.mapAsset);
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
    return _cache[story.id] = StoryScript(list);
  }

  /// The segment the voice is in at [at], found by the clock and never guessed.
  StorySegment? at(Duration at) {
    final ms = at.inMilliseconds;
    for (final s in segments) {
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
