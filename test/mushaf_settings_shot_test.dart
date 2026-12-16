import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_images_page.dart';
import 'package:quran_rooms/mushaf_look.dart';
import 'package:quran_rooms/mushaf_print.dart';
import 'package:quran_rooms/mushaf_settings_page.dart';
import 'package:quran_rooms/theme.dart';

/// إعدادات المصحف: the print, the paper colours and the tajweed entry, all
/// inside the mushaf screen.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    final cairo = File('assets/fonts/Cairo-var.ttf');
    final l = FontLoader('Cairo')
      ..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync())));
    await l.load();
  }

  testWidgets('the mushaf settings page', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal).copyWith(
          textTheme: buildTheme(pal).textTheme.apply(fontFamily: 'Cairo'),
        ),
        home: MushafSettingsPage(
          print: kMushafPrints[1],
          look: kMushafLooks[1],
          store: MushafPageStore(fetchPage: (p, n) async => null),
          onTajweed: () {},
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('إعدادات المصحف'), findsOneWidget);
    expect(find.text('لون الصفحة'), findsOneWidget);
    expect(find.text('كريمي'), findsOneWidget);
    expect(find.text('ورش'), findsOneWidget);
    expect(find.text('المصحف المجوّد'), findsOneWidget);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/mushaf_settings.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
