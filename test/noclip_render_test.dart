import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';

/// Page 106 as it is drawn without the surah stop: the last ayah of an-Nisa at
/// the top, the rest of the printed page under it. This is what a build without
/// the clipping looks like, for comparison with what he sees.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('page 106 without the stop', (tester) async {
    i18n.gLang = 'ar';
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    final key = GlobalKey();
    tester.view.physicalSize = const Size(540 * 2, 1160 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Scaffold(
          backgroundColor: pal.bg,
          body: SafeArea(
            bottom: false,
            child: MushafSheet(page: 106, quran: QuranText.instance!, showFrame: false),
          ),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      return d!.buffer.asUint8List();
    });
    File('/downloads/no_clip_106.png').writeAsBytesSync(png!);
    // ignore: avoid_print
    print('NOCLIP /downloads/no_clip_106.png ${png.length} bytes');
  });
}
