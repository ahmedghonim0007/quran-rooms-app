import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' show HomeDate, HomeHeaderRow;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {'Roboto': '/tmp/mixed.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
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
  for (final w in [393.0, 360.0]) {
    for (final name in ['أحمد', 'أحمد غنيم']) {
      testWidgets('render $w $name', (tester) async {
        i18n.gLang = 'ar';
        SharedPreferences.setMockInitialValues(<String, Object>{});
        skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 23, 15));
        await _fonts();
        tester.view.physicalSize = Size(w * 2, 200);
        // The mark is an asset image: decode it first so the render has it.
        await tester.runAsync(() async {
          for (final a in ['assets/mark_dark.png', 'assets/mark_light.png']) {
            final d = await rootBundle.load(a);
            await ui.instantiateImageCodec(d.buffer.asUint8List());
          }
        });
        tester.view.devicePixelRatio = 2;
        final pal = kPalettes.firstWhere((p) => p.key == 'violet');
        final key = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(pal),
            locale: const Locale('ar'),
            home: Builder(builder: (c) => Material(
              color: c.p.bg,
              child: HomeHeaderRow(nameOverride: name),
            )),
            builder: (c, ww) => Directionality(textDirection: TextDirection.rtl, child: ww!),
          ),
        ));
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 40));
        }
        // Give the mark's image stream a moment, then paint it again.
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 40));
        }
        final nameBox = tester.renderObject<RenderBox>(find.text(name));
        final dateBox = tester.renderObject<RenderBox>(find.byType(HomeDate));
        final tp = tester.widget<Text>(find.text(name)).overflow;
        // ignore: avoid_print
        print('W${w.toInt()} "$name" nameW=${nameBox.size.width.toStringAsFixed(1)} dateW=${dateBox.size.width.toStringAsFixed(1)} overflow=$tp');
        final png = await tester.runAsync(() async {
          final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final img = await b.toImage(pixelRatio: 2);
          return img.toByteData(format: ui.ImageByteFormat.png);
        });
        final tag = name == 'أحمد' ? '' : '_long';
        File('/downloads/hdr_${w.toInt()}$tag.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  }
}
