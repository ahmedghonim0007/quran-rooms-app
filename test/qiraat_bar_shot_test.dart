import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/qiraat_view.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf', 'Roboto': '/tmp/mixed.ttf'}.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  i18n.gLang = 'ar';
  final cases = <String, (String, String, Duration, Duration)>{
    'baqarah_first': ('سورة البقرة', 'سعود الشريم', const Duration(seconds: 12), const Duration(hours: 1, minutes: 27, seconds: 2)),
    'baqarah_end': ('سورة البقرة', 'سعود الشريم', const Duration(hours: 1, minutes: 26, seconds: 50), const Duration(hours: 1, minutes: 27, seconds: 2)),
    'short_first': ('سورة الإخلاص', 'سعود الشريم', const Duration(seconds: 1), const Duration(seconds: 31)),
    'short_end': ('سورة الإخلاص', 'سعود الشريم', const Duration(seconds: 29), const Duration(seconds: 31)),
  };
  for (final e in cases.entries) {
    testWidgets('qiraat bar ${e.key}', (tester) async {
      await _fonts();
      skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 23, 15));
      tester.view.physicalSize = const Size(1179, 420);
      tester.view.devicePixelRatio = 3;
      final pal = kPalettes.firstWhere((p) => p.key == 'violet');
      final key = GlobalKey();
      final (title, sub, at, total) = e.value;
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal),
          locale: const Locale('ar'),
          home: Builder(builder: (c) => Material(
            color: c.p.bg,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: QiraatBar(
                title: title,
                sub: sub,
                at: at,
                total: total,
                playing: true,
                onToggle: () {},
                onSeek: (_) {},
                onShuffle: () {},
                onRepeat: () {},
              ),
            ),
          )),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      final slider = tester.widget<Slider>(find.byType(Slider));
      // ignore: avoid_print
      print('BAR ${e.key}: value=${slider.value} max=${slider.max} ratio=${(slider.value / slider.max).toStringAsFixed(4)}');
      final png = await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3);
        return img.toByteData(format: ui.ImageByteFormat.png);
      });
      File('/downloads/qbar_${e.key}.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }
}
