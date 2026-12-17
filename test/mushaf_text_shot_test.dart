import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_flow.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's own text mushaf, page 151 (الأعراف, juz 8), so it can be compared
/// with the picture he sent.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      final l = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  }

  for (final palKey in <String>['sand', 'ivory', 'calm']) {
    testWidgets('text mushaf page 151 in $palKey', (tester) async {
      i18n.gLang = 'ar';
      await fonts();
      await tester.runAsync(() async {
        await QuranText.load();
        await MushafLines.ensure();
      });
      SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 151});
      await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final pal = kPalettes.firstWhere((p) => p.key == palKey);
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal).copyWith(
            textTheme: buildTheme(pal).textTheme.apply(
              fontFamily: 'Cairo',
              fontFamilyFallback: const ['Amiri', 'KFGQPCHafs'],
            ),
            appBarTheme: buildTheme(pal).appBarTheme.copyWith(
              titleTextStyle: TextStyle(
                fontFamily: 'Cairo',
                fontFamilyFallback: const ['Amiri', 'KFGQPCHafs'],
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: pal.text,
              ),
            ),
          ),
          home: Material(color: pal.bg, child: const SafeArea(child: MushafTab())),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(seconds: 1));
      });
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/mushaf_text_$palKey.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
      expect(find.byType(MushafTab), findsOneWidget);
    });
  }
}
