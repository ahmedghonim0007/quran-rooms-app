import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/tasbih.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The misbaha as he drew it, in the app's night look and its day look.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _page(GlobalKey key, Pal pal) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(pal),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(textDirection: TextDirection.rtl, child: const TasbihPage()),
      ),
    );

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {
      'Cairo': 'assets/fonts/Cairo-var.ttf',
      'Roboto': '/tmp/mixed.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
      'AmiriText': 'assets/fonts/Amiri-Regular.ttf',
    }.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final keyName in <String>['emerald', 'ivory']) {
    testWidgets('tasbih $keyName', (tester) async {
      i18n.gLang = 'ar';
      SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'tasbih_total': 1420, 'tasbih_sound': false});
      skyLight.value = keyName == 'ivory'
          ? const SkyLight(day: 1, warm: .1, arc: .5, at: null)
          : const SkyLight(day: 0, warm: 0, arc: 0, at: null);
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final k = GlobalKey();
      await tester.pumpWidget(_page(k, kPalettes.firstWhere((p) => p.key == keyName)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 90));
      }
      await _shot(tester, k, '/downloads/tasbih_$keyName.png');
    });
  }

  testWidgets('tasbih dhikr sheet', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'tasbih_total': 1420, 'tasbih_sound': false});
    skyLight.value = const SkyLight(day: 1, warm: .1, arc: .5, at: null);
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final k = GlobalKey();
    await tester.pumpWidget(_page(k, kPalettes.firstWhere((p) => p.key == 'ivory')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    // Open the dhikr list the way a thumb would: on the card.
    await tester.tap(find.byType(TasbihPage));
    await tester.tap(find.textContaining('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ').first);
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    await _shot(tester, k, '/downloads/tasbih_sheet.png');
  });
}
