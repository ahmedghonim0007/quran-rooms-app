import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/prayer_screen.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The per-prayer adhan sheet as he meets it: tap المغرب on the prayer screen,
/// pick the muadhin, set how long before.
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
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

const String _cairoManual =
    '{"place":{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"},"method":0,"hanafi":false}';

/// محمد رفعت on المغرب, ten minutes before.
const String _plan = '{"4":{"on":true,"mu":16,"ti":0,"lead":10}}';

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

  testWidgets('the prayer row shows its adhan, and tapping it opens the sheet', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': _cairoManual,
      'adhan_v1': _plan,
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    prayerAskOnOpen = false;
    prayerClock = () => DateTime(2026, 12, 9, 15, 20);
    tester.view.physicalSize = const Size(1620, 3510);
    tester.view.devicePixelRatio = 3;

    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await _shot(tester, key, '/downloads/adhan_rows.png');

    await tester.tap(find.text('المغرب').last);
    await _frames(tester);
    await _frames(tester);
    await _shot(tester, key, '/downloads/adhan_sheet.png');
    prayerClock = null;
  });
}
