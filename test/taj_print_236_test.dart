import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart' show MushafSheet, MushafLines;
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';

/// صفحة ٢٣٦ كما يرسمها المصحف المطبوع، لا كما ترسمها صفحة التجويد.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  testWidgets('printed 236', (tester) async {
    i18n.gLang = 'ar';
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      await (FontLoader(fam)
            ..addFont(Future.value(ByteData.sublistView(b))))
          .load();
    }
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      await (FontLoader('Cairo')
            ..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync()))))
          .load();
    }
    late QuranText quran;
    await tester.runAsync(() async {
      quran = await QuranText.load();
      await MushafLines.ensure();
    });
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ColoredBox(
            color: const Color(0xFFF7F0DE),
            child: MushafSheet(page: 236, quran: quran, showFrame: false),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/print_236.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
