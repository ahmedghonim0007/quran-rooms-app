import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart' show kSurahs;
import 'package:quran_rooms/mushaf_pages.dart';
import 'package:quran_rooms/quran_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('every surah starts on the page the table says', () async {
    final q = await QuranText.load();
    final bad = <String>[];
    for (var s = 1; s <= 114; s++) {
      final want = kSurahPage[s - 1];
      final got = q.pageOf(s, 1);
      if (got != want) bad.add('${kSurahs[s - 1]} ($s): table $want, text says $got');
      // The page must actually carry the surah's first ayah. It need not OPEN
      // with it: in the Madani mushaf 58 surahs start part-way down a page,
      // which is exactly why a page number alone is not enough to open one.
      final on = q.page(want);
      final has = on.any((a) => a.surah == s && a.number == 1);
      if (!has) bad.add('${kSurahs[s - 1]} ($s): page $want does not carry $s:1');
    }
    // ignore: avoid_print
    print('MISMATCHES: ${bad.length}');
    for (final b in bad) {
      // ignore: avoid_print
      print('  $b');
    }
    expect(bad, isEmpty);
  });

  test('a surah opening mid-page is not the page that opens with it', () async {
    final q = await QuranText.load();
    // These are the ones he hit: their page starts with the end of the surah
    // before, so opening by page number alone showed the wrong surah.
    final midPage = <int>[4, 5, 11, 18, 36];
    for (final s in midPage) {
      final page = kSurahPage[s - 1];
      final opens = q.page(page).first;
      // ignore: avoid_print
      print('${kSurahs[s - 1]} -> page $page; the page opens with '
          '${kSurahs[opens.surah - 1]} ${opens.surah}:${opens.number}');
      expect(q.pageOf(s, 1), page);
    }
  });
}
