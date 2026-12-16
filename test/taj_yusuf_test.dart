import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart' show MushafLines;
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tajweed.dart';
import 'package:quran_rooms/tajweed_page.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// يوسف ١١: «مَا لَكَ لَا تَأْمَنَّا» — the assimilated noon, coloured.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    for (final f in const [
      'assets/fonts/KFGQPCHafs.otf',
      'assets/fonts/AmiriQuran.ttf',
    ]) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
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

  testWidgets('يوسف ١١', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    late QuranText quran;
    await tester.runAsync(() async {
      quran = await QuranText.load();
      await MushafLines.ensure();
    });
    final runs = <String, String>{};
    for (final f in const ['/tmp/taj12.json']) {
      final file = File(f);
      if (!file.existsSync()) return;
      final j = jsonDecode(file.readAsStringSync());
      for (final v in (j['verses'] as List).whereType<Map<String, dynamic>>()) {
        runs[v['verse_key'] as String] = v['text_uthmani_tajweed'] as String;
      }
    }
    // What the word is given, letter by letter.
    final buf = StringBuffer();
    for (final r in alignTajweed(runs['12:11']!, quran.ayah(12, 11))) {
      buf.write(r.rule == null ? r.text : '${r.text}[${r.rule!.key}]');
    }
    // ignore: avoid_print
    print('YUSUF11 $buf');

    SharedPreferences.setMockInitialValues(<String, Object>{'ts_page': 236});
    await SharedPreferences.getInstance();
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
        home: TajweedPage(startPage: 236, runs: runs),
        builder: (c, w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/tajweed_236.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
