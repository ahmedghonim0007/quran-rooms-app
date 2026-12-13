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
import 'package:quran_rooms/main.dart' show AppNavBar, MiniPlayer;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The account page and the settings page, as the app opens them: the account
/// page is the last tab, under the bar; settings is a pushed page with a back
/// arrow. The settings row and the reports row moved, so both are checked.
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
  for (var round = 0; round < 3; round++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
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
    'age': 19,
    'gender': 'male',
    'country': 'مصر',
    'plays': 37,
    'p_ver': 1,
    'prayer_v1': '{"place":$_cairoPlaceJson,"method":0,"hanafi":false}',
    'reports': jsonEncode([
      {'room': 'غرفة التلاوة', 'reason': 'محتوى غير لائق', 'detail': 'الصوت مقطوع'},
      {'room': 'إذاعة القرآن الكريم', 'reason': 'مشكلة في الصوت', 'detail': ''},
    ]),
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1179, 2550);
  tester.view.devicePixelRatio = 3;
}

/// The account page is a tab: it sits under the mini player and the bar.
Widget _shell(GlobalKey key, Pal p, Widget body) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: Scaffold(
          backgroundColor: p.bg,
          extendBody: false,
          body: SafeArea(bottom: false, child: body),
          bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
            const MiniPlayer(),
            AppNavBar(p: p, tab: 3, onTap: (int i) {}),
          ]),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

/// A pushed page, the way the app opens settings: full screen, no bar.
Widget _route(GlobalKey key, Pal p, Widget body) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: Scaffold(backgroundColor: p.bg, body: SafeArea(child: body)),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

Pal _lit(String key) {
  final base = kPalettes.firstWhere((p) => p.key == key);
  final light = SkyLight(day: .95, warm: .05, arc: .5, at: DateTime(2026, 12, 13, 13, 10));
  skyLight.value = light;
  return lightedPal(base, light);
}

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

  for (final key in ['navy', 'emerald', 'ivory']) {
    testWidgets('account and settings: $key', (tester) async {
      await _boot(tester);
      prayerClockHook = () => DateTime(2026, 12, 13, 13, 10);
      final pal = _lit(key);

      final kAccount = GlobalKey();
      await tester.pumpWidget(_shell(kAccount, pal, const app.ProfilePage()));
      await _frames(tester);
      await _shot(tester, kAccount, '/downloads/account_${key}.png');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));

      final kSettings = GlobalKey();
      await tester.pumpWidget(_route(kSettings, pal, const app.SettingsPage()));
      await _frames(tester);
      await _shot(tester, kSettings, '/downloads/settings_${key}.png');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
  }
}
