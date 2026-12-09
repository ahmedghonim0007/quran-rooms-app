import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/prayer_screen.dart';
import 'package:quran_rooms/prayer_styles.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The three directions Ahmed is choosing between, photographed at 540 points
/// wide: the home row, the prayer screen at night and the prayer screen in
/// daylight, all with the same real content.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _wrap(GlobalKey key, Widget page, PrayerStyle style) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(skinOf(style)),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Scaffold(body: page),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

Future<void> _frames(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

const String _cairo =
    '{"place":{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"},"method":0,"hanafi":false}';

Future<void> _boot(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'name': 'أحمد',
    'prayer_v1': _cairo,
    'last_track': '{"u":"https://cdn.example/ka.mp3","t":"سورة الكهف — عبد الرحمن السديس","s":"غرف التلاوة · ١٢:٤٠"}',
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1620, 3510);
  tester.view.devicePixelRatio = 3;
}

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final style in PrayerStyle.values) {
    final tag = switch (style) {
      PrayerStyle.gold => 'gold',
      PrayerStyle.night => 'night',
      PrayerStyle.ornament => 'orn',
    };

    testWidgets('$tag home', (tester) async {
      prayerTileStyle = style;
      await _boot(tester);
      final key = GlobalKey();
      await tester.pumpWidget(_wrap(key, app.HomePage(go: (int i) {}), style));
      await _frames(tester);
      await _shot(tester, key, '/downloads/d_${tag}_home.png');
    });

    testWidgets('$tag prayer screen at night', (tester) async {
      prayerTileStyle = style;
      prayerClockHook = () => DateTime(2026, 12, 9, 3, 20);
      await _boot(tester);
      final key = GlobalKey();
      await tester.pumpWidget(_wrap(key, PrayerTimesPage(style: style), style));
      await _frames(tester);
      await _shot(tester, key, '/downloads/d_${tag}_night.png');
    });

    testWidgets('$tag prayer screen in daylight', (tester) async {
      prayerTileStyle = style;
      prayerClockHook = () => DateTime(2026, 12, 9, 13, 5);
      await _boot(tester);
      final key = GlobalKey();
      await tester.pumpWidget(_wrap(key, PrayerTimesPage(style: style), style));
      await _frames(tester);
      await _shot(tester, key, '/downloads/d_${tag}_day.png');
    });
  }
}
