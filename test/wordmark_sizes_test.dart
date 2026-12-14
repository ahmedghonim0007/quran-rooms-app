import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/coins_pill.dart';
import 'package:quran_rooms/gold_wordmark.dart';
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
  testWidgets('wordmark sizes 20 21 22', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1});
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

    Widget block(double word, double pill) => Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 24, top: 10),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text('${word.toInt()} / ${pill.toInt()}',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontFamily: 'Cairo', fontSize: 9, color: pal.text.withValues(alpha: .45))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 16, 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              GoldWordmark(size: word, fontFamily: 'AmiriText', debugPhase: 0),
              const Spacer(),
              CoinCounterPill(coins: 0, height: pill, debugSweep: .45),
            ]),
          ),
          Divider(height: 1, thickness: 1, color: pal.text.withValues(alpha: .08)),
        ]);

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        locale: const Locale('ar'),
        home: Material(
          color: pal.bg,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            block(20, 25),
            block(21, 26),
            block(22, 28),
          ]),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    // Let the coin art decode before the frame is captured.
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.runAsync(() async {
      final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await rb.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/wordmark_sizes.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
