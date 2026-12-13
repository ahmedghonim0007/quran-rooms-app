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
class QiraatReciter {
  QiraatReciter({
    required this.name,
    required this.famous,
    required this.complete,
    required this.base,
    required this.cdnDir,
    required this.surahs,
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
  final int? sizeMb;
  final String? style;

  String urlFor(int surah) => '$base${surah.toString().padLeft(3, '0')}.mp3';

  factory QiraatReciter.fromJson(Map<String, dynamic> j) => QiraatReciter(
        name: j['name_ar'] as String,
        famous: j['famous'] == true,
        complete: j['complete'] == true,
        base: j['base'] as String,
        cdnDir: (j['cdn_dir'] as String?) ?? folderOf(j['base'] as String),
        surahs: <int>[for (final s in (j['surahs'] as List? ?? const [])) (s as num).toInt()],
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

  /// Nothing to play yet: it still shows, with its note, instead of vanishing.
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

  /// The fewest reciters whose surahs together cover every surah this narration
  /// has. One man with the whole narration is shown alone; when nobody has it
  /// all, the two who fill each other's gaps are shown, and only as many as the
  /// coverage really needs. Names people look for win a tie.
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
  for (final hop in hops.skip(1)) {
    if (folderOf(hop) != r.cdnDir) return false;
  }
  return true;
}
