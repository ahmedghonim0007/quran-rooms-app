import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_images_page.dart';
import 'package:quran_rooms/mushaf_print.dart';
import 'package:quran_rooms/mushaf_view.dart' show mushafNight;
import 'package:quran_rooms/theme.dart';

/// المصحف المطبوع: one page as it is really drawn, in day and in night, so a
/// page that comes up cropped can be seen instead of guessed at.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      final l = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  }

  Future<void> shoot(WidgetTester tester, String file, {required bool night}) async {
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
        home: Material(
          color: pal.bg,
          child: MushafPagesPage(
            embedded: true,
            startPage: 2,
            print: kMushafPrints.first,
            // The phone's own store needs path_provider, which a headless test
            // has not got, so the page is fetched straight from the source.
            // A stand-in page of the Madinah print's own shape, with a border
            // on all four sides: if the border is missing at the top or the
            // bottom, the page is being cropped.
            fetchPage: (p, night) async =>
                File('/tmp/p6.png').readAsBytesSync(),
          ),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    // The page comes over the network in the harness, so give it real time.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 4));
    });
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    // Decoding a picture is real work, not fake-clock work: give it real time
    // and pump again so the frame that holds it is the one captured.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(file).writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('the printed page, whole, in day and in night', (tester) async {
    mushafNight.value = false;
    await shoot(tester, '/downloads/print_page.png', night: false);
    mushafNight.value = true;
    await shoot(tester, '/downloads/print_page_night.png', night: true);
    expect(find.byType(MushafPagesPage), findsOneWidget);
  });

  testWidgets('the pages go on downward as he scrolls', (tester) async {
    mushafNight.value = false;
    i18n.gLang = 'ar';
    await fonts();
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal).copyWith(
        textTheme: buildTheme(pal).textTheme.apply(fontFamily: 'Cairo'),
      ),
      home: Material(
        color: pal.bg,
        child: MushafPagesPage(
          embedded: true,
          startPage: 2,
          print: kMushafPrints.first,
          fetchPage: (p, night) async => File('/tmp/p6.png').readAsBytesSync(),
        ),
      ),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 3));
    });
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    // Opens on the page he was reading.
    expect(find.text('٢'), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);
    // One scroll down and the mushaf has gone on to the next page.
    await tester.fling(find.byType(ListView), const Offset(0, -700), 1200);
    await tester.pumpAndSettle();
    expect(find.text('٣'), findsOneWidget);
    // And back up again.
    await tester.fling(find.byType(ListView), const Offset(0, 700), 1200);
    await tester.pumpAndSettle();
    expect(find.text('٢'), findsOneWidget);
  });
}
