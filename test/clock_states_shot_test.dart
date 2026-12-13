import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/icon3d.dart';
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/theme.dart';

/// The clock's four pictures, each under the light it stands for, on a pale
/// look and on a dark one, so all four can be read side by side.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _strip(GlobalKey key, Pal p, List<(String, double)> states) => RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          color: p.bg,
          padding: const EdgeInsets.all(18),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in states)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    icon3d('clock', 92, p),
                    const SizedBox(height: 8),
                    Text(s.$1, style: TextStyle(fontFamily: 'Cairo', fontSize: 11, color: p.text2)),
                  ]),
                ),
            ],
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
  });

  for (final key in const ['sand', 'navy']) {
    testWidgets('clock states on $key', (tester) async {
      tester.view.physicalSize = const Size(1600, 400);
      tester.view.devicePixelRatio = 3;
      final base = kPalettes.firstWhere((p) => p.key == key);
      final states = <(String, double)>[
        ('الفجر - الشروق', .05),
        ('الشروق - المغرب', .5),
        ('المغرب - العشاء', .9),
        ('بعد العشاء', 1),
      ];
      for (var i = 0; i < states.length; i++) {
        skyLight.value = SkyLight(day: .9, warm: .05, arc: states[i].$2, at: DateTime(2026, 12, 13, 13));
        final k = GlobalKey();
        await tester.pumpWidget(MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(body: Center(child: _strip(k, base, [states[i]]))),
        ));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
        for (var f = 0; f < 6; f++) {
          await tester.pump(const Duration(milliseconds: 80));
        }
        await _shot(tester, k, '/downloads/clock_${key}_$i.png');
      }
    });
  }
}
