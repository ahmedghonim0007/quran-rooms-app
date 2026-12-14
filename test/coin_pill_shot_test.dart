import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/coins_pill.dart';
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
  return b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo'), primaryTextTheme: b.primaryTextTheme.apply(fontFamily: 'Cairo'));
}

void main() {
  testWidgets('coin pill frames', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    // one frame per 1/8 of the sweep
    for (var f = 0; f < 8; f++) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme(pal),
          home: ColoredBox(
            color: pal.bg,
            child: Center(child: CoinCounterPill(coins: 1240, height: 40, debugSweep: f / 7)),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      await tester.pump(Duration.zero);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/pill_f$f.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    // does the real animation actually move?
    final keyA = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: keyA,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(pal),
        home: ColoredBox(color: pal.bg, child: const Center(child: CoinCounterPill(coins: 1240, height: 40))),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 16));
    Future<List<int>> shot(GlobalKey k) async {
      final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      return png!.buffer.asUint8List();
    }

    late List<int> a1, a2;
    await tester.runAsync(() async => a1 = await shot(keyA));
    await tester.pump(const Duration(milliseconds: 900));
    await tester.runAsync(() async => a2 = await shot(keyA));
    var diff = 0;
    for (var i = 0; i < a1.length && i < a2.length; i++) {
      if (a1[i] != a2[i]) diff++;
    }
    print('ANIM_DIFF_BYTES=$diff of ${a1.length}');

    // the pill in the home header
    final key2 = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key2,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _theme(pal),
        locale: const Locale('ar'),
        home: Material(
          color: pal.bg,
          child: Column(children: [
            Container(height: 44, color: pal.bg),
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              color: pal.bg,
              child: Row(children: [
                Text('سكون', style: TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w900, color: pal.text)),
                const Spacer(),
                Icon(Icons.notifications_none_rounded, size: 23, color: pal.icon),
                const SizedBox(width: 10),
                const CoinCounterPill(coins: 1240, height: 38),
              ]),
            ),
            Expanded(child: app.HomePage(go: (i) {})),
          ]),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.runAsync(() async {
      final b = key2.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/pill_home.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
  });
}
