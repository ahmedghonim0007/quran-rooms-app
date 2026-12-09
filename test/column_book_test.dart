import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The column holds the whole book: one surah runs into the next, and a jump
/// to a surah in another range lands instead of locking the frame.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot(WidgetTester tester, int page, GlobalKey key) async {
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
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': page, 'ms_night': true});
    app.prefs = await SharedPreferences.getInstance();
    app.themeIdx.value = 1;
    tester.view.physicalSize = const Size(540 * 2, 1160 * 2);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'navy');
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
  }

  Future<void> shot(WidgetTester tester, GlobalKey key, String path) async {
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      return d!.buffer.asUint8List();
    });
    File(path).writeAsBytesSync(png!);
    // ignore: avoid_print
    print('BOOK $path ${png.length} bytes');
  }

  testWidgets('one surah runs into the next', (tester) async {
    final key = GlobalKey();
    // Page 385: the last ayahs of النمل, then the opening of القصص.
    await boot(tester, 385, key);
    expect(tester.widgetList<MushafSheet>(find.byType(MushafSheet)).map((w) => w.page), contains(385));
    await shot(tester, key, '/downloads/col_boundary.png');
  }, timeout: const Timeout(Duration(seconds: 180)));

  testWidgets('a jump to another surah lands', (tester) async {
    final key = GlobalKey();
    await boot(tester, 370, key);
    await tester.tap(find.byIcon(Icons.menu_rounded).first);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.tap(find.text('النمل'));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    expect(tester.widgetList<MushafSheet>(find.byType(MushafSheet)).map((w) => w.page), contains(377));
    await shot(tester, key, '/downloads/col_jump.png');
  }, timeout: const Timeout(Duration(seconds: 180)));
}
