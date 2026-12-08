import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';

/// Renders one page with a range armed across the page break, so the rings that
/// belong to the two ends of the range can be told apart from any ring the page
/// itself adds for its own slice of the range.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final page in const [2, 3]) {
    testWidgets('range page $page', (tester) async {
      i18n.gLang = 'ar';
      for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
        final ic = File(f);
        if (ic.existsSync()) {
          final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
          await l.load();
        }
      }
      for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
        final b = File(f).readAsBytesSync();
        final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
        final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
        await l.load();
      }
      await tester.runAsync(() async {
        await QuranText.load();
        await MushafLines.ensure();
      });
      final q = QuranText.instance!;
      final p2 = q.page(2);
      final p3 = q.page(3);
      final from = p2.length > 1 ? p2[1] : p2.first;
      final to = p3.length > 2 ? p3[2] : p3.last;
      final refs = <String>[
        for (final a in q.page(page))
          if (a.surah == from.surah && a.number >= from.number && a.number <= to.number)
            '${a.surah}:${a.number}',
      ];
      final ends = <String>{'${from.surah}:${from.number}', '${to.surah}:${to.number}'};
      // ignore: avoid_print
      print('RANGE ${from.surah}:${from.number} .. ${to.surah}:${to.number} on page $page -> $refs ends=$ends');
      tester.view.physicalSize = const Size(540 * 2, 1160 * 2);
      tester.view.devicePixelRatio = 2;
      final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal),
          home: Scaffold(
            backgroundColor: pal.bg,
            body: Center(
              child: SizedBox(
                width: 528,
                height: 1100,
                child: MushafSheet(page: page, quran: q, range: refs, rangeEnds: ends),
              ),
            ),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      final png = await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        return b!.buffer.asUint8List();
      });
      File('/downloads/range_after_$page.png').writeAsBytesSync(png!);
      // ignore: avoid_print
      print('RANGE /downloads/range_after_$page.png ${png.length} bytes');
    }, timeout: const Timeout(Duration(seconds: 60)));
  }
}
