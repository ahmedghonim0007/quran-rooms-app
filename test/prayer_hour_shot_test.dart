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
import 'package:quran_rooms/prayer_screen.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The prayer-times screen at two hours of the same day: the hour moves the
/// paper, warm when the sun is low and cool at night, and the ink stays dark.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _frames(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 260)));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

const String _cairoPlaceJson =
    '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

Future<void> _boot(WidgetTester tester) async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
  SharedPreferences.setMockInitialValues(<String, Object>{
    'name': 'أحمد',
    'prayer_v1': '{"place":$_cairoPlaceJson,"method":0,"hanafi":false}',
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1179, 2550);
  tester.view.devicePixelRatio = 3;
}

Widget _wrap(GlobalKey key, Pal p) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: Scaffold(backgroundColor: p.bg, body: SafeArea(child: const PrayerTimesPage())),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  });

  // Noon and late night, on the pale sand look and on navy.
  for (final hour in const [
    [1, 12, 0.98, 0.02, 0.45, 'day'],
    [2, 21, 0.05, 0.20, 1.0, 'night'],
  ]) {
    for (final key in const ['sand', 'navy']) {
      testWidgets('prayer screen on $key at ${hour[5]}', (tester) async {
        await _boot(tester);
        prayerClockHook = () => DateTime(2026, 12, 13, hour[1] as int);
        skyLight.value = SkyLight(
          day: (hour[2] as double),
          warm: (hour[3] as double),
          arc: (hour[4] as double),
          at: DateTime(2026, 12, 13, hour[1] as int),
        );
        final pal = kPalettes.firstWhere((p) => p.key == key);
        final k = GlobalKey();
        await tester.pumpWidget(_wrap(k, pal));
        await _frames(tester);
        await _shot(tester, k, '/downloads/hour_${key}_${hour[5]}.png');
      });
    }
  }
}
