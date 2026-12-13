import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/prayer_screen.dart';
import 'package:quran_rooms/prayer_styles.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The prayer-times screen on a pale ground: every name, time and the
/// countdown have to read as dark ink on paper.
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

Future<void> _loadFonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Future<void> _boot(WidgetTester tester) async {
  await _loadFonts();
  SharedPreferences.setMockInitialValues(<String, Object>{
    'name': 'أحمد',
    'prayer_v1': '{"place":$_cairoPlaceJson,"method":0,"hanafi":false}',
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1179, 2550);
  tester.view.devicePixelRatio = 3;
}

Widget _wrap(GlobalKey key, Pal pal) {
  final p = pal;
  return RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(p),
      locale: const Locale('ar'),
      home: Scaffold(backgroundColor: p.bg, body: SafeArea(child: const PrayerTimesPage())),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ),
  );
}

void main() {
  setUpAll(() async {
    // The app's own text falls back to the phone's system font; in a test there
    // is none, so the default family is given an Arabic-capable face.
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final ic = File(f);
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final key in const ['rose', 'ivory', 'teal', 'mono', 'sand', 'calm']) {
    testWidgets('prayer screen on $key', (tester) async {
      await _boot(tester);
      final pal = kPalettes.firstWhere((p) => p.key == key);
      final k = GlobalKey();
      await tester.pumpWidget(_wrap(k, pal));
      await _frames(tester);
      await _shot(tester, k, '/downloads/lt_prayer_${key}.png');
    });
  }

  testWidgets('prayer screen on rose with the ornament look', (tester) async {
    await _boot(tester);
    final pal = kPalettes.firstWhere((p) => p.key == 'rose');
    final k = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: k,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: Scaffold(backgroundColor: pal.bg, body: SafeArea(child: const PrayerTimesPage(style: PrayerStyle.gold))),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await _frames(tester);
    await _shot(tester, k, '/downloads/lt_prayer_rose_gold.png');
  });
}
