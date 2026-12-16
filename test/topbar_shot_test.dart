import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
    'AmiriText': 'assets/fonts/Amiri-Regular.ttf',
    'AmiriQuran': 'assets/fonts/AmiriQuran.ttf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    await (FontLoader(e.key)
          ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync()))))
        .load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync()))))
        .load();
  }
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await rb.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
  });

  for (final key in ['ivory', 'navy']) {
    testWidgets('top bar on $key', (tester) async {
      final pal = kPalettes.firstWhere((p) => p.key == key);
      final b = buildTheme(pal);
      final g = GlobalKey();
      tester.view.physicalSize = const Size(1080, 300);
      tester.view.devicePixelRatio = 3;
      await tester.pumpWidget(RepaintBoundary(
        key: g,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo')),
          locale: const Locale('ar'),
          home: Scaffold(
            backgroundColor: pal.bg,
            body: SafeArea(child: const app.HomeTopBar()),
          ),
          builder: (c, w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 400));
      // The coin pile is an asset; give the decode a real chance to finish, or
      // the pill is photographed without its coin.
      for (var i = 0; i < 6; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 120)));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await _shot(tester, g, 'topbar_$key');
    });
  }
}
