import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/frame_art.dart';

void main() {
  testWidgets('frames sheet', (tester) async {
    final fr = buildFrames();
    expect(fr.length, 50);
    const cols = 5;
    const cell = 220.0;
    final rows = (fr.length / cols).ceil();
    tester.view.physicalSize = Size(cols * cell, rows * cell);
    tester.view.devicePixelRatio = 1;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ColoredBox(
          color: const Color(0xFF0D1220),
          child: Wrap(children: [
            for (final f in fr)
              SizedBox(
                width: cell,
                height: cell,
                child: Stack(alignment: Alignment.center, children: [
                  Container(width: cell * .62, height: cell * .62, decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFF2A3350))),
                  CustomPaint(size: Size(cell, cell), painter: FramePainter(f, .3)),
                ]),
              ),
          ]),
        ),
      ),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await rb.toImage(pixelRatio: 1);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/frames_sheet.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
