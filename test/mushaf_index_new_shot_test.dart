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

/// The surah index as he asked for it: one flat surface, hairlines, the number
/// in an eight-pointed star.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final palKey in const ['navy', 'calm']) {
    testWidgets('surah index shot $palKey', (tester) async {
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
      for (final e in const {
        'KFGQPCHafs': ['assets/fonts/KFGQPCHafs.otf'],
        'AmiriQuran': ['assets/fonts/AmiriQuran.ttf'],
        'AmiriText': ['assets/fonts/Amiri-Regular.ttf', 'assets/fonts/Amiri-Bold.ttf'],
        'Cairo': ['assets/fonts/Cairo-var.ttf'],
      }.entries) {
        final l = FontLoader(e.key);
        for (final f in e.value) {
          if (File(f).existsSync()) l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
        }
        await l.load();
      }
      await tester.runAsync(() async {
        await QuranText.load();
        await MushafLines.ensure();
      });
      SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 236});
      app.prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(540 * 2, 1160 * 2);
      tester.view.devicePixelRatio = 2;
      final pal = kPalettes.firstWhere((p) => p.key == palKey);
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

      await shot('/downloads/idx_topbar_$palKey.png');
      await tester.tap(find.byIcon(Icons.menu_rounded).first);
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await shot('/downloads/idx_new_$palKey.png');
      await tester.drag(find.byType(ListView).first, const Offset(0, -700));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await shot('/downloads/idx_new_${palKey}_2.png');
    }, timeout: const Timeout(Duration(seconds: 180)));
  }
}
