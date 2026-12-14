import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/hadith.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _page(GlobalKey key, Pal pal, Widget child) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(pal),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(textDirection: TextDirection.rtl, child: child),
      ),
    );

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf', 'AmiriText': 'assets/fonts/Amiri-Regular.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final keyName in <String>['emerald', 'ivory']) {
    testWidgets('hadith library $keyName', (tester) async {
      i18n.gLang = 'ar';
      SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
      skyLight.value = keyName == 'ivory'
          ? const SkyLight(day: 1, warm: .1, arc: .5, at: null)
          : const SkyLight(day: 0, warm: 0, arc: 0, at: null);
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final k = GlobalKey();
      await tester.pumpWidget(_page(k, kPalettes.firstWhere((p) => p.key == keyName), const HadithLibraryPage()));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 120));
      }
      await _shot(tester, k, '/downloads/hadith_lib_$keyName.png');
    });
  }

  testWidgets('hadith book and page', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    skyLight.value = const SkyLight(day: 0, warm: 0, arc: 0, at: null);
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final k = GlobalKey();
    await tester.pumpWidget(_page(k, kPalettes.firstWhere((p) => p.key == 'emerald'), const HadithBookPage(book: HadithBook('nawawi', 'الأربعون النووية', 'للإمام يحيى بن شرف النووي', 'nawawi', Color(0xFF8A6A2A)))));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await _shot(tester, k, '/downloads/hadith_book.png');
  });

  testWidgets('hadith page', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    skyLight.value = const SkyLight(day: 1, warm: .1, arc: .5, at: null);
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final k = GlobalKey();
    final list = await HadithStore.i.load(const HadithBook('bukhari', 'صحيح البخاري', 'للإمام محمد بن إسماعيل البخاري', 'bukhari', Color(0xFF7E1F1F)));
    final h = list.firstWhere((x) => x.number == 1);
    await tester.pumpWidget(_page(k, kPalettes.firstWhere((p) => p.key == 'ivory'), HadithPage(book: kHadithBooks.first, hadith: h)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await _shot(tester, k, '/downloads/hadith_page.png');
  });
}
