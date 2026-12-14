import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart';
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {
      'Roboto': '/tmp/mixed.ttf',
      'Cairo': 'assets/fonts/Cairo-var.ttf',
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

  testWidgets('home all tiles', (tester) async {
    i18n.gLang = 'ar';
    StoryFeed.fetch = (Uri url) async => http.Response(File('assets/stories/episodes.json').readAsStringSync(), 200);
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    app.prefs = await SharedPreferences.getInstance();
    skyLight.value = const SkyLight(day: 0, warm: 0, arc: 0, at: null);
    tester.view.physicalSize = const Size(393 * 2, 2100 * 2);
    tester.view.devicePixelRatio = 2;
    final k = GlobalKey();
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    await tester.pumpWidget(RepaintBoundary(
      key: k,
      child: MaterialApp(
        theme: buildTheme(pal),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Scaffold(body: Directionality(textDirection: TextDirection.rtl, child: HomePage(go: (_) {}))),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await _shot(tester, k, '/downloads/home_all.png');
    for (final secs in <int>[6, 21, 61, 121, 301, 601]) {
      await tester.pump(Duration(seconds: secs));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
