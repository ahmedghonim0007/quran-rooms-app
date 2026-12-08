import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/mushaf_view.dart';

/// Measures what the reading tab actually sets on every page at the phone
/// width the reference screenshots come from, so the type size the mushaf ends
/// up with is a measured number and not an estimate.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('page metrics at 393 dp', (tester) async {
    final sizes = <int, double>{};
    final ratios = <int, double>{};
    await tester.runAsync(() async {
      for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
        final b = File(f).readAsBytesSync();
        final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
        final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
        await l.load();
      }
      await MushafLines.ensure();
      const sheet = 381.0; // 393 dp phone less the sheet's 6 dp padding each side
      const frame = 700.0; // reading area at 393 x 852
      for (var page = 1; page <= 604; page++) {
        final slots = page <= 2 ? math.max(1, MushafLines.lineCount(page)) : MushafLayout.slots;
        final pitch = frame / slots;
        final leadSlots =
            page <= 2 ? 0 : math.min(slots - 1, math.max(0, MushafLines.firstSlot(page) - 1));
        final textH = frame - leadSlots * pitch;
        final lay = MushafLayout.fromLines(page, sheet, textH, slots: slots - leadSlots);
        sizes[page] = lay.size;
        ratios[page] = lay.size / lay.lineH;
      }
    });

    final uniform = (381.0 - 2 * 381.0 * 0.030) * kUniformSize * 0.998;
    final all = sizes.values.toList()..sort();
    double q(double p) => all[(p * (all.length - 1)).round()];
    final below = sizes.entries.where((e) => e.value < uniform - 0.001).map((e) => e.key).toList()
      ..sort();
    // ignore: avoid_print
    print('METRICS uniform=$uniform min=${all.first.toStringAsFixed(2)} '
        'p5=${q(.05).toStringAsFixed(2)} median=${q(.5).toStringAsFixed(2)} '
        'p95=${q(.95).toStringAsFixed(2)} max=${all.last.toStringAsFixed(2)}');
    // ignore: avoid_print
    print('METRICS pages below the uniform size: ${below.length} of 604 -> $below');
    // ignore: avoid_print
    print('METRICS page 73 size=${sizes[73]!.toStringAsFixed(2)} '
        'size/lineH=${ratios[73]!.toStringAsFixed(3)}  page 367 '
        'size=${sizes[367]!.toStringAsFixed(2)} size/lineH=${ratios[367]!.toStringAsFixed(3)}');
    expect(sizes.length, 604);
  });

  testWidgets('how many pages would step below each candidate uniform size', (tester) async {
    final floorFit = <int, double>{};
    await tester.runAsync(() async {
      for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
        final b = File(f).readAsBytesSync();
        final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
        final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
        await l.load();
      }
      await MushafLines.ensure();
      const sheet = 381.0;
      const ref = 10.0;
      const ros = 1.62;
      const floorGap = 0.04;
      final w = sheet - 2 * sheet * 0.030;
      for (var page = 1; page <= 604; page++) {
        var widest = 0.0;
        for (final line in MushafLines.lines(page)) {
          var sum = 0.0;
          for (var i = 0; i < line.length; i++) {
            final word = line[i][1];
            final isNum = RegExp(r'^[\u0660-\u0669]+$').hasMatch(word);
            sum += isNum ? ref * ros : MushafLayout.wordWidth(word, ref);
            if (i > 0) sum += ref * floorGap;
          }
          if (sum > widest) widest = sum;
        }
        floorFit[page] = widest > 0 ? w * ref / widest : 0;
      }
    });
    final vals = floorFit.values.toList()..sort();
    double q(double p) => vals[(p * (vals.length - 1)).round()];
    // ignore: avoid_print
    print('FLOOR p1=${q(.01).toStringAsFixed(2)} p5=${q(.05).toStringAsFixed(2)} '
        'p10=${q(.10).toStringAsFixed(2)} median=${q(.5).toStringAsFixed(2)}');
    for (final u in const [18.0, 18.5, 19.0, 19.5, 20.0]) {
      final below = floorFit.entries.where((e) => e.value < u - 0.001).length;
      // ignore: avoid_print
      print('FLOOR uniform $u dp -> $below of 604 pages step below it');
    }
  });
}
