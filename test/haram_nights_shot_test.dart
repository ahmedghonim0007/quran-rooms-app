import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/haram_recitations.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _fonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
    'AmiriQuran': 'assets/fonts/AmiriQuran.ttf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  Future<void> shoot(WidgetTester tester, String path) async {
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
          locale: const Locale('ar'),
          home: HaramRecitationsPage(onPlay: (_, __) async {}),
          builder: (c, w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ),
    );
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, path);
  }

  testWidgets('reader page with the taraweeh nights', (tester) async {
    gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    await shoot(tester, '/downloads/haram_list.png');
    await tester.tap(find.text('ياسر الدوسري'));
    await tester.pumpAndSettle();
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
          locale: const Locale('ar'),
          home: HaramRecitationsPage(onPlay: (_, __) async {}),
          builder: (c, w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ياسر الدوسري'));
    await tester.pumpAndSettle();
    await _shot(tester, key, '/downloads/haram_reader.png');
    // scroll down to the nights section
    await tester.scrollUntilVisible(find.text('ليالي التراويح'), 400,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await _shot(tester, key, '/downloads/haram_reader_nights.png');
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    await _shot(tester, key, '/downloads/haram_reader_nights2.png');
  }, timeout: const Timeout(Duration(seconds: 120)));
}
