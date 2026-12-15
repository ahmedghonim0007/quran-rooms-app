import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The surah sheet in the shape Ahmed asked for: surahs only, and an ayah
/// search that finds an ayah typed without tashkeel. Rendered at 720x1600,
/// the Galaxy A05 screen, so a narrow phone is what the shot shows.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('surah sheet and ayah search', (tester) async {
    i18n.gLang = 'ar';
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    final rb = File('/tmp/mixed.ttf');
    if (rb.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(rb.readAsBytesSync())));
      await l.load();
    }
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      if (!File(f).existsSync()) continue;
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 62});
    app.prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Scaffold(
          backgroundColor: pal.bg,
          body: Material(color: Colors.transparent, child: const SafeArea(bottom: false, child: MushafTab())),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    Future<void> shot(String path) async {
      final png = await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        return img.toByteData(format: ui.ImageByteFormat.png);
      });
      if (!Directory('/downloads').existsSync()) return;
      File(path).writeAsBytesSync(png!.buffer.asUint8List());
    }

    await shot('/downloads/sheet_0_mushaf.png');

    await tester.tap(find.byTooltip('ابحث عن آية'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.enterText(find.byType(TextField).last, 'ان الله');
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await shot('/downloads/sheet_2_search.png');
    expect(find.textContaining('نتيجة'), findsWidgets);

    // The book icon is gone: the surahs live in the index behind the
    // hamburger now, so this sheet is only reached through the shot hook.
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: Scaffold(backgroundColor: pal.bg, body: surahSheetForShot()),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await shot('/downloads/sheet_1_surahs.png');
  });
}
