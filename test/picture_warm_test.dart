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

/// A turn must not record a page's picture inside the gesture: the neighbours
/// are recorded while the reader is still looking at this page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('neighbours are recorded before the turn', (tester) async {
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
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
      await tester.pump(const Duration(milliseconds: 32));
    }
    await tester.pumpAndSettle();

    final view = find.byType(PageView);
    final r0 = MushafSheet.recorded;
    final p0 = MushafSheet.painted;
    await tester.fling(view, const Offset(-300, 0), 700);
    await tester.pumpAndSettle();
    final forward = MushafSheet.recorded - r0;
    final paintedForward = MushafSheet.painted - p0;

    final r1 = MushafSheet.recorded;
    await tester.fling(view, const Offset(300, 0), 700);
    await tester.pumpAndSettle();
    final back = MushafSheet.recorded - r1;
    // ignore: avoid_print
    print('WARMPIC forward_records=$forward back_records=$back painted=$paintedForward');
    expect(forward, 0, reason: 'the next page was recorded while idle');
    expect(back, 0, reason: 'the page he came from is still in the cache');
    expect(paintedForward, greaterThan(0), reason: 'the turn did paint');
  });
}
