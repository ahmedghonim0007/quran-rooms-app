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

/// Counts what a page turn actually does: how many page widgets are built, how
/// many pages are measured, and how many pages have their words shaped, split
/// between the gesture itself and the frames after the finger lifts.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('turn cost', (tester) async {
    i18n.gLang = 'ar';
    for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final ic = File(f);
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
    }
    final rb = File('/tmp/mixed.ttf');
    if (rb.existsSync()) {
      final l = FontLoader('Roboto')
        ..addFont(Future.value(ByteData.sublistView(rb.readAsBytesSync())));
      await l.load();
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
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 3});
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
    // Let the idle warm-up of the neighbours run, then start counting.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 32));
    }
    await tester.pumpAndSettle();

    final view = find.byType(PageView);
    expect(view, findsOneWidget);

    for (var i = 0; i < 8; i++) {
      await tester.idle();
      await tester.pump(const Duration(milliseconds: 16));
    }
    MushafLayout.traceMeasure = true;
    MushafLayout.measuredKeys.clear();
    var b0 = MushafSheet.builds;
    var m0 = MushafLayout.measured;
    var s0 = _shaped();
    // ignore: avoid_print
    print('WARM builds=$b0 measured=$m0 shaped=$s0 warmed=${MushafLayout.warmed}');

    // The gesture: a fling to the next page, then the settle.
    await tester.fling(view, const Offset(-300, 0), 700);
    await tester.pump();
    final bMid = MushafSheet.builds;
    final mMid = MushafLayout.measured;
    final sMid = _shaped();
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('SETTLE builds=${MushafSheet.builds - bMid} measured=${MushafLayout.measured - mMid} shaped=${_shaped() - sMid}');
    final bEnd = MushafSheet.builds;
    final mEnd = MushafLayout.measured;
    final sEnd = _shaped();
    // ignore: avoid_print
    print('KEYS ' + MushafLayout.measuredKeys.join(' , '));
    // ignore: avoid_print
    print('TURN builds=${bEnd - b0} measured=${mEnd - m0} shaped=${sEnd - s0}');

    // Frames after everything has come to rest: nothing should be built,
    // measured or shaped.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final bIdle = MushafSheet.builds;
    final mIdle = MushafLayout.measured;
    final sIdle = _shaped();
    // ignore: avoid_print
    print('REST builds=${bIdle - bEnd} measured=${mIdle - mEnd} shaped=${sIdle - sEnd}');

    // Turn back: the page we came from must paint from the cache.
    await tester.fling(view, const Offset(300, 0), 700);
    await tester.pumpAndSettle();
    final bBack = MushafSheet.builds;
    final mBack = MushafLayout.measured;
    final sBack = _shaped();
    // ignore: avoid_print
    print('BACK builds=${bBack - bIdle} measured=${mBack - mIdle} shaped=${sBack - sIdle}');

    // The claims that matter: no page is measured or shaped after the gesture,
    // and turning back to a page shapes nothing.
    expect(mIdle - mEnd, 0, reason: 'nothing measured at rest');
    expect(sIdle - sEnd, 0, reason: 'nothing shaped at rest');
    expect(mBack - mEnd, 0, reason: 'no page measured on the way back');
    expect(sBack - sEnd, 0, reason: 'no page shaped on the way back');
  });
}

int _shaped() => MushafLayout.shaped;
