import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show AppNavBar;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Frames of the continuous reader, so the mode can be looked at as it moves.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('vertical reader', (tester) async {
    i18n.gLang = 'ar';
    for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final ic = File(f);
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
    }
    final rb = File('/tmp/mixed.ttf');
    if (rb.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(rb.readAsBytesSync())));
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
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 3, 'ms_vertical': true});
    app.prefs = await SharedPreferences.getInstance();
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
          extendBody: true,
          body: Material(color: Colors.transparent, child: const SafeArea(bottom: false, child: MushafTab())),
          bottomNavigationBar: AppNavBar(p: pal, tab: 1, onTap: (_) {}),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(ListView), findsOneWidget, reason: 'the pages run down the screen');
    final lv = tester.widget<ListView>(find.byType(ListView));
    final del = lv.childrenDelegate as SliverChildBuilderDelegate;
    // ignore: avoid_print
    print('VERT pages in the column: ${del.childCount} (al-Baqara runs 2..49)');
    expect(del.childCount, 48, reason: 'the column stops at the end of the surah');

    Future<void> shot(int n) async {
      final png = await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        return b!.buffer.asUint8List();
      });
      File('/downloads/vert_$n.png').writeAsBytesSync(png!);
      // ignore: avoid_print
      print('VERT /downloads/vert_$n.png ${png.length} bytes');
    }

    await shot(0);
    for (var i = 1; i <= 5; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -420));
      for (var k = 0; k < 6; k++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await shot(i);
    }

    // The bar's mode button takes it back to pages that turn, on the same page.
    await tester.tap(find.byIcon(Icons.swap_horiz_rounded));
    for (var k = 0; k < 8; k++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.byType(PageView), findsOneWidget, reason: 'sideways again');
    expect(find.byType(ListView), findsNothing);
    final prefs = await SharedPreferences.getInstance();
    // ignore: avoid_print
    print('VERT saved mode ${prefs.getBool('ms_vertical')} page ${prefs.getInt('ms_page')}');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
