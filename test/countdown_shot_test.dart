import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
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

void main() {
  setUpAll(() async {
    for (final e in {
      'Roboto': '/tmp/mixed.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
      'MaterialIcons': 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    // A saved place, so the home page has a next prayer to count down to.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'prayer_v1': '{"place":{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"},"method":4,"hanafi":false}',
    });
  });

  testWidgets('the home page with a place set', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final p = lightedPal(kPalettes[0], skyLight.value);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(p),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Scaffold(
          backgroundColor: p.bg,
          body: SafeArea(bottom: false, child: app.HomePage(go: (int i) {})),
          bottomNavigationBar: app.AppNavBar(p: p, tab: 0, onTap: (int i) {}),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _shot(tester, key, '/downloads/home_countdown.png');
  });
}
