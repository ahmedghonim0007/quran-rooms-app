import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhkar.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show HomePage, SettingsPage, dayMode;
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/translation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

const String _cairo =
    '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

Widget _wrap(GlobalKey key, Pal p, Widget child) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: child,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

Pal get _day => inMode(kPalettes.firstWhere((p) => p.key == 'calm'), true);

void main() {
  setUpAll(() async {
    for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final ic = File(f);
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  Future<void> seed() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
      'day': true,
    });
  }

  Future<void> shot(WidgetTester tester, Widget child, String path, {String lang = 'ar'}) async {
    await seed();
    dayMode.value = true;
    i18n.gLang = lang;
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, _day, child));
    for (var pass = 0; pass < 2; pass++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 90));
      }
    }
    await _shot(tester, key, path);
  }

  testWidgets('day home', (tester) async {
    await shot(tester, HomePage(go: (_) {}), '/downloads/day_home.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('day settings', (tester) async {
    await shot(tester, const SettingsPage(), '/downloads/day_settings.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('day adhkar hub', (tester) async {
    await shot(tester, const AdhkarPage(), '/downloads/day_adhkar.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('day translation spanish', (tester) async {
    await shot(tester, const TranslationScreen(surah: 1, ayah: 1), '/downloads/day_translation_es.png', lang: 'es');
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('day translation hausa no edition', (tester) async {
    await shot(tester, const TranslationScreen(surah: 1, ayah: 1), '/downloads/day_translation_ha.png', lang: 'ha');
  }, timeout: const Timeout(Duration(seconds: 120)));
}
