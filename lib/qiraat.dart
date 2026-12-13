import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// The ten recitations, as the catalogue of what actually exists on the
/// servers: twenty narrations, every reciter's own base folder, and the surahs
/// that reciter really has. Nothing here is assumed to run from 1 to 114.
///
/// The one rule the servers force on us: a link is never served from the folder
/// it names. mp3quran answers with a redirect to a CDN folder of its own, and
/// when a file is missing it can answer with a *different reciter's* file, a
/// perfectly good MP3 of the wrong voice. So a link is only played when every
/// step of its redirect chain stays inside the folder that reciter is known to
/// resolve to. [chainOk] is that check, and it is the reason a missing surah
/// says «الملف مش متاح» instead of quietly playing someone else.
/// Arabic as people type it: no diacritics, no tatweel, alef forms and hamza
/// seats folded, teh marbuta as heh, alef maqsura as yeh. Two spellings of one
/// name then compare equal, which is what lets «بليله» and «بليلة» be one man.
String plainArabic(String s) {
  var t = s.replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '');
  t = t.replaceAll(RegExp('[أإآٱ]'), 'ا');
  t = t.replaceAll('ة', 'ه').replaceAll('ى', 'ي');
  t = t.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  // Spaces go too: «عبدالله» and «عبد الله» are the same man typed two ways.
  return t.replaceAll(RegExp(r'\s+'), '');
}

/// The name a man is known by, when the catalogue files him under another
/// spelling. Keyed by [plainArabic] of what the catalogue holds.
const Map<String, String> knownNames = {
  'عليجابر': 'عبد الله جابر',
  'بندربليله': 'بندر بليلة',
};

/// The man's name without the recording suffix the catalogue adds: «(مجود)»,
/// «(مصحف معلم)».
String nameWithoutStyle(String name) =>
    name.replaceAll(RegExp(r'\s*\([^)]*\)\s*$'), '').trim();

/// The reciters Ahmed named as the ones he wants to see first. They lead every
/// narration they appear in; everyone else follows them in the same list.
const List<String> wantedReciters = [
  'محمد صديق المنشاوي',
  'محمود خليل الحصري',
  'محمود علي البنا',
  'عبدالباسط عبدالصمد',
  'محمد أيوب',
  'عبد الله جابر',
  'مصطفى إسماعيل',
  'عبدالرحمن السديس',
  'سعود الشريم',
  'ياسر الدوسري',
  'مشاري العفاسي',
  'ماهر المعيقلي',
  'بندر بليلة',
  'أحمد ديبان',
];

/// Whether this is one of the names he asked for, forgiving the spelling the
/// catalogue uses: a family name alone finds its man.
bool isWanted(String name) {
  final n = plainArabic(name);
  for (final w in wantedReciters) {
    final k = plainArabic(w);
    if (n == k || n.endsWith(k) || k.endsWith(n)) return true;
  }
  return false;
}

/// One reciter as a person, with every recording of his as a choice: مرتل,
/// مجود, مصحف معلم, or two takes of the same style. The list shows people, not
/// rows, so nobody appears three times for having three recordings.
class QiraatVoice {
  QiraatVoice({required this.name, required this.variants});

  final String name;
  final List<QiraatReciter> variants;

  bool get famous => variants.any((v) => v.famous);

  /// The most surahs any of his recordings has.
  List<int> get surahs {
    var best = <int>[];
    for (final v in variants) {
      if (v.surahs.length > best.length) best = v.surahs;
    }
    return best;
  }

  /// The styles he has, in the order they should be offered.
  List<String> get styles {
    final out = <String>[];
    for (final v in variants) {
      final s = v.style ?? 'مرتل';
      if (!out.contains(s)) out.add(s);
    }
    const order = ['مرتل', 'مجود', 'مصحف معلم'];
    out.sort((a, b) {
      final ia = order.indexOf(a), ib = order.indexOf(b);
      return (ia < 0 ? 9 : ia).compareTo(ib < 0 ? 9 : ib);
    });
    return out;
  }

  bool covers(Set<int> all) => variants.any((v) => v.surahs.toSet().containsAll(all));
}

class QiraatReciter {
  QiraatReciter({
    required this.name,
    required this.famous,
    required this.complete,
    required this.base,
    required this.cdnDir,
    required this.surahs,
    this.files = const {},
    this.sizeMb,
    this.style,
  });

  final String name;

  /// The names most people look for, shown before the rest.
  final bool famous;
  final bool complete;
  final String base;

  /// Where this reciter's files really live after the redirect. Learned once,
  /// at catalogue time, and stored with him.
  final String cdnDir;

  /// The surah numbers this reciter has a file for, ascending.
  final List<int> surahs;

  /// The real file name per surah, where the host does not use «001.mp3».
  /// Read once from the host's own metadata and kept here, so the app never
  /// guesses a name and never asks the network what it already knows.
  final Map<int, String> files;
  final int? sizeMb;
  final String? style;

  /// Where the file really is, without the redirect that would have to be
  /// followed: the folder this man's links were measured to resolve to. A queue
  /// of a whole narration can be built from these at once, and a missing file
  /// stops there instead of quietly turning into another reciter's voice.
  String directUrlFor(int surah) {
    final name = _encoded(surah);
    if (cdnDir.startsWith('@')) return '$base$name';
    return '$cdnDir$name';
  }

  String urlFor(int surah) => '$base${_encoded(surah)}';

  /// The file name as a url. A community host names its files after the surah,
  /// with spaces and apostrophes in them: sent raw, the request never reaches
  /// the file at all.
  String _encoded(int surah) => Uri.encodeComponent(
      files[surah] ?? '${surah.toString().padLeft(3, '0')}.mp3');

  factory QiraatReciter.fromJson(Map<String, dynamic> j) => QiraatReciter(
        name: j['name_ar'] as String,
        famous: j['famous'] == true,
        complete: j['complete'] == true,
        base: j['base'] as String,
        cdnDir: (j['cdn_dir'] as String?) ?? folderOf(j['base'] as String),
        surahs: <int>[for (final s in (j['surahs'] as List? ?? const [])) (s as num).toInt()],
        files: <int, String>{
          for (final e in ((j['files'] as Map?) ?? const {}).entries)
            int.parse(e.key as String): e.value as String,
        },
        sizeMb: (j['size_mb'] as num?)?.toInt(),
        style: j['style'] as String?,
      );
}

class QiraatRiwayah {
  QiraatRiwayah({
    required this.id,
    required this.name,
    required this.qiraah,
    required this.complete,
    required this.reciters,
    this.note,
  });

  final String id;
  final String name;
  final String qiraah;
  final bool complete;

  /// Why a narration has nothing to play, in the catalogue's own words.
  final String? note;
  final List<QiraatReciter> reciters;

  /// Nothing to play at all: the narration is left out of the list rather than
  /// shown greyed out, because a narration you cannot hear is not a choice.
  bool get soon => reciters.isEmpty;

  /// The names people look for first, then the rest by name.
  List<QiraatReciter> get ordered {
    final list = <QiraatReciter>[...reciters];
    list.sort((a, b) {
      if (a.famous != b.famous) return a.famous ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  /// Every surah this narration has, across all its reciters.
  Set<int> get allSurahs => <int>{for (final r in reciters) ...r.surahs};

  /// Every reciter as one person, however many recordings he has, in the order
  /// people look for: the famous first, then by name.
  List<QiraatVoice> get voices {
    final byKey = <String, List<QiraatReciter>>{};
    for (final r in reciters) {
      byKey.putIfAbsent(plainArabic(nameWithoutStyle(r.name)), () => <QiraatReciter>[]).add(r);
    }
    final list = <QiraatVoice>[
      for (final e in byKey.entries)
        QiraatVoice(name: knownNames[e.key] ?? nameWithoutStyle(e.value.first.name), variants: e.value),
    ];
    list.sort((a, b) {
      if (a.famous != b.famous) return a.famous ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  /// The names he asked for, in every narration they really recite: they lead
  /// the list, and everyone else follows them in the same list.
  List<QiraatVoice> get lead {
    final list = <QiraatVoice>[
      for (final v in voices)
        if (isWanted(v.name)) v,
    ];
    list.sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  /// Everyone he did not name, whether they have the whole narration or part
  /// of it: shown with how much they have, never as if they had it all.
  List<QiraatVoice> get rest {
    final list = <QiraatVoice>[
      for (final v in voices)
        if (!isWanted(v.name)) v,
    ];
    list.sort((a, b) {
      if (a.famous != b.famous) return a.famous ? -1 : 1;
      return a.name.compareTo(b.name);
    });
    return list;
  }

  /// Every surah of this narration and who actually recites it: his own voice
  /// where he has it, and the man who fills the gap where he does not. A
  /// narration therefore opens on all 114, never on a short list.
  Map<int, QiraatReciter> get schedule {
    final out = <int, QiraatReciter>{};
    for (final v in voices) {
      for (final r in v.variants) {
        for (final s in r.surahs) {
          out.putIfAbsent(s, () => r);
        }
      }
    }
    return out;
  }

  /// The reciters who have the whole narration, names people look for first.
  /// They are what the list leads with, because a complete recitation is what
  /// someone choosing a narration is looking for.
  List<QiraatVoice> get whole {
    final all = allSurahs;
    return <QiraatVoice>[
      for (final v in voices)
        if (all.isNotEmpty && v.covers(all)) v,
    ];
  }

  /// Everyone else, in the same list after them, each labelled with how much of
  /// the narration he has.
  List<QiraatVoice> get partial {
    final all = allSurahs;
    return <QiraatVoice>[
      for (final v in voices)
        if (all.isEmpty || !v.covers(all)) v,
    ];
  }

  /// The fewest reciters whose surahs together cover every surah this narration
  /// has. Kept for the coverage check the tests run.
  List<QiraatReciter> get covering {
    final order = ordered;
    final union = <int>{for (final r in order) ...r.surahs};
    final left = <int>{...union};
    final pool = <QiraatReciter>[...order];
    final picked = <QiraatReciter>[];
    while (left.isNotEmpty && pool.isNotEmpty) {
      pool.sort((a, b) {
        final ca = a.surahs.where(left.contains).length;
        final cb = b.surahs.where(left.contains).length;
        if (ca != cb) return cb.compareTo(ca);
        if (a.famous != b.famous) return a.famous ? -1 : 1;
        return a.name.compareTo(b.name);
      });
      final best = pool.removeAt(0);
      final add = best.surahs.where(left.contains).toSet();
      if (add.isEmpty) break;
      picked.add(best);
      left.removeAll(add);
    }
    return picked;
  }

  factory QiraatRiwayah.fromJson(Map<String, dynamic> j) => QiraatRiwayah(
        id: j['id'] as String,
        name: j['name_ar'] as String,
        qiraah: (j['qiraah_ar'] as String?) ?? '',
        complete: j['complete'] == true,
        note: j['note_ar'] as String?,
        reciters: <QiraatReciter>[
          for (final r in (j['reciters'] as List? ?? const []))
            QiraatReciter.fromJson(r as Map<String, dynamic>),
        ],
      );
}

/// Whose file plays [surah] when he opened [selected]: the selected reciter's
/// own whenever he has that surah, and only for the surahs he really leaves out
/// the narration's filler. Nothing here may return a reciter the page did not
/// name, so a row's label and the file it plays can never disagree.
QiraatReciter voiceFor(QiraatRiwayah riwayah, QiraatReciter selected, int surah) {
  if (selected.surahs.contains(surah)) return selected;
  final fill = riwayah.schedule[surah];
  if (fill != null && fill.surahs.contains(surah)) return fill;
  return selected;
}

/// One man inside one narration: what his screen needs to offer his other
/// narrations.
class QiraatAppearance {
  const QiraatAppearance({required this.riwayah, required this.voice});

  final QiraatRiwayah riwayah;
  final QiraatVoice voice;
}

class Qiraat {
  Qiraat._(this.riwayahs);

  static Qiraat? _instance;
  static Qiraat? get instance => _instance;

  static Future<Qiraat> load() async {
    final ready = _instance;
    if (ready != null) return ready;
    final raw = await rootBundle.loadString('assets/qiraat/manifest.json');
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final list = <QiraatRiwayah>[
      for (final r in (map['riwayahs'] as List))
        QiraatRiwayah.fromJson(r as Map<String, dynamic>),
    ];
    return _instance = Qiraat._(list);
  }

  final List<QiraatRiwayah> riwayahs;

  /// Every narration one man really recites, so his screen can offer them all
  /// and he never has to go back to the narration list to hear him another way.
  List<QiraatAppearance> appearancesOf(String name) {
    final key = plainArabic(name);
    final out = <QiraatAppearance>[];
    for (final r in riwayahs.where((r) => !r.soon)) {
      for (final v in r.voices) {
        if (plainArabic(v.name) == key) out.add(QiraatAppearance(riwayah: r, voice: v));
      }
    }
    return out;
  }

  int get reciterCount => riwayahs.fold(0, (n, r) => n + r.reciters.length);
}

/// The folder a link sits in, with its trailing slash. Two links are in the
/// same folder when this string is equal, which is stricter than a prefix test:
/// `.../basit/` and `.../basit/Almusshaf-Al-Mojawwad/` are different folders.
String folderOf(String url) {
  final cut = url.indexOf('?');
  final clean = cut < 0 ? url : url.substring(0, cut);
  final slash = clean.lastIndexOf('/');
  return slash < 0 ? clean : clean.substring(0, slash + 1);
}

/// Whether a redirect chain stayed inside this reciter's own folders.
///
/// [hops] is every URL the request visited, starting with the one we asked for
/// and ending with the one that answered. The first must be in the reciter's
/// own base folder, and every later hop must be in the CDN folder he is known
/// to resolve to. A hop anywhere else means the server answered with a file
/// that is not his, which is exactly what a missing surah does.
bool chainOk(QiraatReciter r, List<String> hops) {
  if (hops.isEmpty) return false;
  if (folderOf(hops.first) != folderOf(r.base)) return false;
  if (r.cdnDir.startsWith('@')) {
    // A community host hands the file to one of its own mirrors. The mirror is
    // fine as long as it is still that host's, still carries the item, and is
    // still the same file — anything else is a different recitation.
    final item = r.cdnDir.split(':').last;
    final host = r.cdnDir.substring(1).split(':').first;
    final want = Uri.parse(hops.first).pathSegments.last;
    for (final hop in hops.skip(1)) {
      final u = Uri.parse(hop);
      if (!u.host.endsWith(host)) return false;
      if (!u.pathSegments.contains(item)) return false;
      if (u.pathSegments.isEmpty || u.pathSegments.last != want) return false;
    }
    return true;
  }
  for (final hop in hops.skip(1)) {
    if (folderOf(hop) != r.cdnDir) return false;
  }
  return true;
}
