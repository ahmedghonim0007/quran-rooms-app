import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show AppNavBar;
import 'package:quran_rooms/mushaf_quarters.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The index in the night look, one shot per tab.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('index in the night look', (tester) async {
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
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    // الفرقان ٢١ is the first ayah of juz 19, so the index opens there.
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 370});
    app.prefs = await SharedPreferences.getInstance();
    app.themeIdx.value = 1;
    tester.view.physicalSize = const Size(540 * 2, 1160 * 2);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'navy');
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

    Future<void> shot(String path) async {
      final png = await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        return b!.buffer.asUint8List();
      });
      File(path).writeAsBytesSync(png!);
      // ignore: avoid_print
      print('IDX $path ${png.length} bytes');
    }

    await tester.tap(find.byIcon(Icons.menu_rounded).first);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.textContaining('الفرقان والشعراء والنمل'), findsWidgets, reason: 'the juz he is in, named');
    expect(find.textContaining('آياتها'), findsWidgets, reason: 'each surah says its ayah count');
    await shot('/downloads/idx_surahs.png');

    await tester.tap(find.text('الأرباع'));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.textContaining('من أول'), findsWidgets, reason: 'each quarter says where it opens');
    await shot('/downloads/idx_quarters.png');

    // Land on the first quarter of the juz and see where he ends up.
    // A quarter of the surah he is already in, so the column keeps its range.
    await tester.tap(find.textContaining('من أول الشعراء ٥٢').first, warnIfMissed: false);
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(Drawer), findsNothing, reason: 'the index closes behind him');
    await shot('/downloads/idx_landed.png');
    await tester.pump(const Duration(seconds: 7));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 160));
    }
    await shot('/downloads/idx_landed_faded.png');
  }, timeout: const Timeout(Duration(seconds: 120)));
}
