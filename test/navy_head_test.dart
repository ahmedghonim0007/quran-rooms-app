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
    'Roboto': 'assets/fonts/Cairo-var.ttf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    await (FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())))).load();
  }
}

ThemeData _theme(Pal p) {
  final b = buildTheme(p);
  return b.copyWith(
      textTheme: b.textTheme.apply(fontFamily: 'Cairo'),
      primaryTextTheme: b.primaryTextTheme.apply(fontFamily: 'Cairo'));
}

void main() {
  testWidgets('navy home heading', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    for (final k in ['navy', 'emerald']) {
      final pal = kPalettes.firstWhere((p) => p.key == k);
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme(pal),
          locale: const Locale('ar'),
          home: Material(
            color: pal.bg,
            child: app.HomePage(go: (i) {}),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/home_$k.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 16));
  });
}
