import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';

/// The last page of a surah stops at its last ayah, even when that ayah sits in
/// the middle of the printed page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a surah stops at its last ayah', () async {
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

    var midPage = 0;
    String? example;
    for (var s = 1; s <= 114; s++) {
      final n = q.ayahCount(s);
      final p = q.pageOf(s, n);
      final full = MushafLayout.fromLines(p, 528, 1066, slots: 15);
      final tail = full.lines.last.toks.last.ref;
      final want = '$s:$n';
      final clip = full.clippedTo(want);
      expect(
        clip.lines.last.toks.last.ref,
        want,
        reason: 'surah $s ends at $want on page $p',
      );
      expect(
        clip.lines.length <= full.lines.length,
        isTrue,
        reason: 'clipping never adds a line',
      );
      // The kept lines keep their printed measure, so no word moves.
      final kept = clip.lines.length - 1;
      expect(
        clip.lines[kept].natural,
        full.lines[kept].natural,
        reason: 'the last kept line keeps the width the print gave it',
      );
      if (tail != want) {
        midPage++;
        example ??= 'surah $s ends at $want, page $p runs on to $tail';
      }
    }
    // ignore: avoid_print
    print('CLIP surahs ending mid-page: $midPage of 114');
    // ignore: avoid_print
    print('CLIP example: $example');
    expect(midPage, greaterThan(0), reason: 'some surah does end mid-page');
  });
}
