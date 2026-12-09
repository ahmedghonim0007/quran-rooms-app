import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The home screen with the prayer-times header on top, at phone size, in the
/// day and in the night light. Same header component as the prayer screen.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _home(GlobalKey key) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'emerald')),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(textDirection: TextDirection.rtl, child: Scaffold(body: app.HomePage(go: (_) {}))),
      ),
    );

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

  for (final day in <bool>[true, false]) {
    testWidgets('home header ${day ? 'day' : 'night'}', (tester) async {
      i18n.gLang = 'ar';
      // The same moment and the same place as the prayer-times render, so the
      // two screens can be compared line for line.
      prayerClockHook = () => DateTime(2026, 12, 9, 15, 42);
      SharedPreferences.setMockInitialValues(<String, Object>{
        'name': 'أحمد',
        'prayer_v1': jsonEncode(<String, dynamic>{
          'place': <String, dynamic>{'label': 'المنوفية', 'lat': 30.5972, 'lon': 30.9876, 'tz': 'Africa/Cairo', 'auto': false, 'country': 'EG'},
          'method': 0,
          'hanafi': false,
        }),
        'last_track': jsonEncode(<String, String>{'u': 'https://example.test/a.mp3', 't': 'سورة الرحمن', 's': 'محمد رفعت'}),
      });
      app.prefs = await SharedPreferences.getInstance();
      skyLight.value = day
          ? const SkyLight(day: 1, warm: .1, arc: .5, at: null)
          : const SkyLight(day: 0, warm: 0, arc: 0, at: null);
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final key = GlobalKey();
      await tester.pumpWidget(_home(key));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      await _shot(tester, key, '/downloads/home_header_${day ? 'day' : 'night'}.png');
    });
  }
}
