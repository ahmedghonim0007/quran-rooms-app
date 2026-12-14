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

void main() {
  testWidgets('home with wordmark and pill', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1, 'coins': 1240});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final pal = kPalettes.firstWhere((p) => p.key == 'navy');
    final b = buildTheme(pal);
    final theme = b.copyWith(
        textTheme: b.textTheme.apply(fontFamily: 'Cairo'),
        primaryTextTheme: b.primaryTextTheme.apply(fontFamily: 'Cairo'));

    for (final entry in {1: 2200, 2: 5200}.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme,
          locale: const Locale('ar'),
          home: Material(
            color: pal.bg,
            child: Column(children: [
              const SizedBox(height: 8),
              const app.HomeHeaderRow(),
              Expanded(child: app.HomePage(go: (i) {})),
            ]),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      // Let the wipe reach the requested moment of its cycle.
      for (var ms = 0; ms < entry.value; ms += 200) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.runAsync(() async {
        final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await rb.toImage(pixelRatio: 3);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/home_1.0.251_${entry.key}.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
