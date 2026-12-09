import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';

/// The column ends at the last ayah of the surah, not at the bottom of the
/// printed page: the blank under a surah that stops mid-page is not scrolled
/// into.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a surah foot is as tall as its words', () async {
    for (final f in const [
      'assets/fonts/KFGQPCHafs.otf',
      'assets/fonts/AmiriQuran.ttf',
    ]) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    await QuranText.load();
    await MushafLines.ensure();
    final q = QuranText.instance!;
    const box = 1110.0;

    var short = 0;
    for (var s = 1; s <= 114; s++) {
      final n = q.ayahCount(s);
      final p = q.pageOf(s, n);
      final h = MushafSheet.contentHeight(p, 528, box, q, endRef: '$s:$n');
      expect(h, greaterThan(0), reason: 'surah $s has a foot');
      expect(h, lessThanOrEqualTo(box), reason: 'surah $s never exceeds a page');
      if (h < box) short++;
    }
    // ignore: avoid_print
    print('FOOT surahs ending above the page bottom: $short of 114');
    expect(short, greaterThan(70), reason: "most surahs stop mid-page");

    // The extreme case: a surah whose last ayah is the first line of its page.
    expect(
      MushafSheet.contentHeight(589, 528, box, q, endRef: '83:36'),
      lessThan(box * 0.2),
    );
  });
}
