import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/gold_wordmark.dart';

Future<void> _fonts() async {
  final f = File('assets/fonts/Amiri-Regular.ttf');
  if (f.existsSync()) {
    await (FontLoader('AmiriText')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
  }
}

void main() {
  testWidgets('wipe frames', (tester) async {
    await _fonts();
    const n = 14;
    for (var i = 0; i < n; i++) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ColoredBox(
            color: const Color(0xFF0E1621),
            child: Center(child: GoldWordmark(size: 21, fontFamily: 'AmiriText', debugPhase: i / n)),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.runAsync(() async {
        final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await rb.toImage(pixelRatio: 3);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/wipe_f_${i.toString().padLeft(2, '0')}.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
