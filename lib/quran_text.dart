import 'dart:convert';

import 'package:flutter/services.dart';

import 'mushaf_pages.dart';

/// One ayah of the page being read.
class Ayah {
  const Ayah(this.surah, this.number, this.text);

  /// Surah number, 1 to 114.
  final int surah;

  /// Ayah number inside its surah.
  final int number;

  /// The Uthmani text, with the basmala already lifted off the first ayah of a
  /// surah so the page can set it as its own band.
  final String text;
}

/// The Quran text the app ships: the Tanzil Uthmani file, one ayah per line as
/// `surah|ayah|text`, indexed once and then read page by page through the
/// 604-page table in mushaf_pages.dart.
class QuranText {
  QuranText._(this._verses, this.basmala);

  static QuranText? _instance;

  /// The text is loaded once and shared: the reading tab, the surah index and
  /// the download screen all read the same copy.
  static Future<QuranText> load() async {
    final ready = _instance;
    if (ready != null) return ready;
    final raw = await rootBundle.loadString('assets/quran/uthmani.txt');
    final map = <String, String>{};
    for (final line in const LineSplitter().convert(raw)) {
      final i = line.indexOf('|');
      if (i <= 0) continue;
      final j = line.indexOf('|', i + 1);
      if (j <= 0) continue;
      map['${line.substring(0, i)}:${line.substring(i + 1, j)}'] = line.substring(j + 1).trim();
    }
    final b = map['1:1'] ?? '';
    return _instance = QuranText._(map, b);
  }

  static QuranText? get instance => _instance;

  final Map<String, String> _verses;

  /// The basmala as the shipped text writes it, so the band and the ayahs agree.
  final String basmala;

  String ayah(int surah, int number) => _verses['$surah:$number'] ?? '';

  /// The ayahs of [page] (1 to 604) in reading order.
  List<Ayah> page(int page) {
    final out = <Ayah>[];
    if (page < 1 || page > kPageCount) return out;
    final r = kPageRanges[page - 1];
    for (var i = 0; i + 2 < r.length; i += 3) {
      final surah = r[i], first = r[i + 1], last = r[i + 2];
      for (var a = first; a <= last; a++) {
        var text = ayah(surah, a);
        if (a == 1 && surah != 1 && surah != 9 && basmala.isNotEmpty && text.startsWith(basmala)) {
          text = text.substring(basmala.length).trim();
        }
        out.add(Ayah(surah, a, text));
      }
    }
    return out;
  }

  /// Where each ayah is set: built once from the page table, then reused.
  Map<String, int>? _where;

  Map<String, int> get _index {
    final w = _where;
    if (w != null) return w;
    final m = <String, int>{};
    for (var pg = 1; pg <= kPageCount; pg++) {
      final r = kPageRanges[pg - 1];
      for (var i = 0; i + 2 < r.length; i += 3) {
        for (var a = r[i + 1]; a <= r[i + 2]; a++) {
          m['${r[i]}:$a'] = pg;
        }
      }
    }
    return _where = m;
  }

  /// The page [number] of [surah] is set on.
  int pageOf(int surah, int number) => _index['$surah:$number'] ?? kSurahPage[surah - 1];

  /// How many ayahs [surah] has.
  int ayahCount(int surah) {
    var n = 0;
    while (ayah(surah, n + 1).isNotEmpty) {
      n++;
    }
    return n;
  }

  /// The surahs that begin on [page], in order.
  List<int> surahsStartingOn(int page) {
    final out = <int>[];
    for (var s = 1; s <= 114; s++) {
      if (kSurahPage[s - 1] == page) out.add(s);
    }
    return out;
  }

  /// The surah a reader is in when [page] is open.
  int surahOfPage(int page) {
    final ayahs = this.page(page);
    return ayahs.isEmpty ? 1 : ayahs.first.surah;
  }
}

const String _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

/// 367 as ٣٦٧.
String arDigits(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final d = int.tryParse(ch);
    b.write(d == null ? ch : _arabicDigits[d]);
  }
  return b.toString();
}
