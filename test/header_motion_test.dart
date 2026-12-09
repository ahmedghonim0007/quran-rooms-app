import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/prayer_styles.dart';

/// Frames of the prayer-times header with the slow sky: clouds all day, a
/// flock of birds crossing in daylight, and the cost of painting one frame.
void main() {
  Widget scene(PrayerStyle st, SkyLight l, double t, double d) => SizedBox(
        width: 372,
        height: 190,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: PrayerScene(style: st, pal: lightedPal(skinOf(st), l), light: l, t: t, drift: d),
        ),
      );

  testWidgets('frames', (tester) async {
    tester.view.physicalSize = const Size(1116, 3100);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    const day = SkyLight(day: 1, warm: .1, arc: .5, at: null);
    const night = SkyLight(day: 0, warm: 0, arc: 0, at: null);
    final frames = <Widget>[
      scene(PrayerStyle.night, day, .25, .02),
      scene(PrayerStyle.night, day, .25, .27),
      scene(PrayerStyle.night, day, .27, .31),
      scene(PrayerStyle.night, day, .25, .70),
      scene(PrayerStyle.night, night, .25, .30),
    ];
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: const Color(0xFF222222),
          child: Column(mainAxisSize: MainAxisSize.min, children: [for (final f in frames) Padding(padding: const EdgeInsets.all(4), child: f)]),
        ),
      ),
    ));
    await tester.pump();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/header_motion_frames.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });

  testWidgets('paint cost', (tester) async {
    tester.view.physicalSize = const Size(1116, 570);
    tester.view.devicePixelRatio = 3;
    const day = SkyLight(day: 1, warm: .1, arc: .5, at: null);
    final p = lightedPal(skinOf(PrayerStyle.night), day);
    final out = StringBuffer();
    for (final mode in <String>['no-drift', 'clouds only', 'clouds + birds']) {
      final sw = Stopwatch();
      for (var i = 0; i < 300; i++) {
        final d = mode == 'no-drift' ? 0.0 : (mode == 'clouds only' ? .6 + i * 1e-4 : .25 + i * 1e-4);
        await tester.pumpWidget(Directionality(
          textDirection: TextDirection.rtl,
          child: RepaintBoundary(child: PrayerScene(style: PrayerStyle.night, pal: p, light: day, t: (i % 100) / 100, drift: d)),
        ));
        if (i >= 20) sw.start();
        tester.binding.renderView.child!.markNeedsPaint();
        await tester.pump();
        final layer = tester.binding.renderView.debugLayer;
        if (layer != null && i >= 20) {}
        sw.stop();
      }
      out.writeln('$mode: ${(sw.elapsedMicroseconds / 280).toStringAsFixed(0)} us per frame (host build+paint record)');
    }
    // ignore: avoid_print
    print(out);
  });
}
