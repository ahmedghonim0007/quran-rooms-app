import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show AppNavBar;
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// How often a mushaf page is painted while the reader is still, and while it
/// is being dragged. A still page should paint zero times; a moving one should
/// paint once per frame.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The sideways turn is gone: the reader only goes down now, so the only
  // paint budget worth guarding is the one for the column.
  for (final vertical in const [true]) {
    testWidgets('paints while going down', (tester) async {
      i18n.gLang = 'ar';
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
      SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 3, 'ms_vertical': vertical});
      await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(540 * 2, 1160 * 2);
      tester.view.devicePixelRatio = 2;
      final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Scaffold(
          backgroundColor: pal.bg,
          extendBody: true,
          body: Material(
            color: Colors.transparent,
            child: const SafeArea(bottom: false, child: MushafTab()),
          ),
          bottomNavigationBar: AppNavBar(p: pal, tab: 1, onTap: (_) {}),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ));
      await tester.pumpAndSettle();
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 32));
      }
      await tester.pumpAndSettle();

      // Still: six frames with nothing moving.
      var p0 = MushafSheet.painted;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final still = MushafSheet.painted - p0;

      // Moving: ten frames of a drag in progress.
      final target = vertical ? find.byType(Scrollable).first : find.byType(PageView);
      final g = await tester.startGesture(tester.getCenter(target));
      p0 = MushafSheet.painted;
      var frames = 0;
      for (var i = 0; i < 10; i++) {
        await g.moveBy(vertical ? const Offset(0, -60) : const Offset(-40, 0));
        await tester.pump(const Duration(milliseconds: 16));
        frames++;
      }
      final moving = MushafSheet.painted - p0;
      await g.up();
      await tester.pumpAndSettle();
      p0 = MushafSheet.painted;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final after = MushafSheet.painted - p0;
      // ignore: avoid_print
      print('PAINTS mode=${vertical ? 'vertical' : 'horizontal'} still=$still moving=$moving frames=$frames after=$after');
      expect(still, 0, reason: 'a still page is not painted again');
    });
  }
}
