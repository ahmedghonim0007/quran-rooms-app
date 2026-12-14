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
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Photographs the prayer-times screens at 540 points wide, which is the width
/// Ahmed asked to see them at, so the design can be checked before anything is
/// built or published.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _wrap(GlobalKey key, Widget page) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[0]),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Scaffold(body: page),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

/// The scene animates forever and the countdown ticks, so nothing here can
/// settle; pump a fixed number of frames instead.
Future<void> _frames(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

const String _cairoAuto =
    '{"place":{"label":"موقعي الحالي","lat":30.0444,"lon":31.2357,"tz":"Africa/Cairo","auto":true,"country":""},"method":0,"hanafi":false}';
const String _cairoManual =
    '{"place":{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"},"method":0,"hanafi":false}';

Future<void> _boot(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1620, 3510); // 540 x 1170 points at 3x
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

  testWidgets('home row with the prayer tile', (tester) async {
    await _boot(tester, <String, Object>{'name': 'أحمد'});
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, app.HomePage(go: (int i) {})));
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_home.png');
    // The home page starts the stories refresh, whose retry timers outlive the
    // tree; walk them out so the test ends with nothing pending.
    for (final s in <int>[6, 21, 61, 121, 301, 601]) {
      await tester.pump(Duration(seconds: s));
    }
  });

  testWidgets('first open asks for the location and offers both ways', (tester) async {
    prayerAskOnOpen = false; // no platform dialog in the test
    await _boot(tester, <String, Object>{'name': 'أحمد'});
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_chooser.png');
  });

  testWidgets('automatic place with the next prayer and countdown', (tester) async {
    await _boot(tester, <String, Object>{'name': 'أحمد', 'prayer_v1': _cairoAuto});
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_auto.png');
  });

  testWidgets('manual place, settings sheet and city list', (tester) async {
    await _boot(tester, <String, Object>{'name': 'أحمد', 'prayer_v1': _cairoManual});
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_manual.png');

    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_settings.png');
  });

  testWidgets('the scene in daylight, with the next prayer after dhuhr', (tester) async {
    prayerClockHook = () => DateTime(2026, 12, 9, 15, 42);
    await _boot(tester, <String, Object>{'name': 'أحمد', 'prayer_v1': _cairoManual});
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_day.png');
    prayerClockHook = null;
  });

  testWidgets('the city list that ships offline', (tester) async {
    prayerAskOnOpen = false;
    await _boot(tester, <String, Object>{'name': 'أحمد'});
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await tester.tap(find.text('يدوي').last);
    await _frames(tester);
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_cities.png');
  });
}
