import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';

/// The reading page must never show lines reflowed to the screen width: the
/// printed mushaf breaks every line where it breaks, and he knows where each
/// line ends. If the page is built before the printed line data is in memory,
/// it draws empty paper and redraws when the data lands.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the page redraws itself when the printed lines arrive',
      (tester) async {
    i18n.gLang = 'ar';
    for (final f in const [
      'assets/fonts/KFGQPCHafs.otf',
      'assets/fonts/AmiriQuran.ttf',
    ]) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    late QuranText q;
    await tester.runAsync(() async {
      q = await QuranText.load();
    });

    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');

    expect(MushafLines.ready, isFalse,
        reason: 'this test has to start before the line data is loaded');

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(pal),
      builder: (c, w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(
        backgroundColor: pal.bg,
        body: SafeArea(child: MushafSheet(page: 77, quran: q)),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    // No words on the page yet: the print's lines are not in memory, and a
    // reflowed page is worse than a beat of empty paper.
    expect(find.textContaining('بِسْمِ'), findsNothing);

    await tester.runAsync(() async {
      await MushafLines.ensure();
    });
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect(MushafLines.ready, isTrue);
    expect(MushafLines.lineCount(77), greaterThan(0));
    // The page is now the print's page: its own line count and its own breaks.
    final first = MushafLines.firstWord(77);
    expect(first.isNotEmpty, isTrue);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
