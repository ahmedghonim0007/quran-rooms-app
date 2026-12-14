import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/gold_wordmark.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf', 'Gulzar': '/tmp/fonts/Gulzar-Regular.ttf'}.entries) {
    final f = File(e.value);
    if (f.existsSync()) {
      await (FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
    }
  }
}

void main() {
  testWidgets('wordmark wipe frames', (tester) async {
    await _fonts();
    tester.view.physicalSize = const Size(900, 400);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'navy');
    final theme = buildTheme(pal);

    for (final f in [0, 5]) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Cairo')),
          home: Material(
            color: pal.bg,
            child: Center(
              child: GoldWordmark(size: 26, fontFamily: 'Gulzar', debugPhase: f == 0 ? 0.0 : 0.5),
            ),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 20));
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/wmg_f$f.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 16));
  });
}
