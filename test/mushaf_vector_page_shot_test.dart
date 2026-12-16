import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_images_page.dart';
import 'package:quran_rooms/mushaf_print.dart';
import 'package:quran_rooms/mushaf_svg.dart';
import 'package:quran_rooms/theme.dart';

/// A vector print on the reading screen: the page drawn from the print's own
/// artwork, its name in the header, and the night page made by swapping the ink
/// and the paper rather than downloading a second set.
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

  testWidgets('a vector print reads day and night', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    final warsh = File('/tmp/qws/001-warsh.svg');
    if (!warsh.existsSync()) return;
    Uint8List? png;
    await tester.runAsync(() async {
      png = await renderMushafPage(warsh.readAsStringSync());
    });
    expect(png, isNotNull);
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
        home: MushafPagesPage(
          startPage: 1,
          print: kMushafPrints[1],
          fetchPage: (p, n) async => png,
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    // The picture is decoded off the frame: give it real time, not fake time.
    await tester.runAsync(() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await tester.pump();
      }
    });
    await tester.pump();
    expect(find.text('ورش'), findsOneWidget);
    expect(find.byIcon(Icons.layers_rounded), findsOneWidget);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/warsh_day.png').writeAsBytesSync(data!.buffer.asUint8List());
    });

    // Night: the same picture, ink and paper swapped.
    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    await tester.runAsync(() async {
      for (var i = 0; i < 25; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 40));
        await tester.pump();
      }
    });
    await tester.pump();
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/warsh_night.png').writeAsBytesSync(data!.buffer.asUint8List());
    });
  });
}
