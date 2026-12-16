import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_flow.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/tartil_page.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tartil_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ترتيل on the page: the words he said come back green, the ones the model
/// heard wrong go amber, and the page is otherwise the print it always was.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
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
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  }

  testWidgets('the page graded', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 106});
    await SharedPreferences.getInstance();
    final q = QuranText.instance!;
    const page = 106;
    final words = tartilPageWords(<({String ref, String text})>[
      for (final a in q.page(page)) (ref: '${a.surah}:${a.number}', text: a.text),
    ]);
    // The first ayah of the page read right, but for one word the model
    // misheard, which goes amber.
    final said = <String>{for (final w in words.take(6)) w.key};
    final flagged = <String>{words[6].key};
    said.remove(words[6].key);

    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Material(
          color: pal.bg,
          child: SafeArea(
            child: MushafSheet(
              page: page,
              quran: q,
              saidWords: said,
              redWords: flagged,
            ),
          ),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/tartil_page.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    expect(words.length, greaterThan(10));
    expect(said.length, 6);
  });

  testWidgets('the mushaf page carries no تسميع', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 106});
    await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Material(color: pal.bg, child: const SafeArea(child: MushafTab())),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    // The reading page is the print and nothing else: no mic, no pill.
    expect(find.text('ترتيل'), findsNothing);
    expect(find.text('بسمع…'), findsNothing);
    expect(find.byIcon(Icons.mic_rounded), findsNothing);
  });

  testWidgets('the تسميع screen', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'ts_page': 106});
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
        home: const TartilPage(),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.text('تسميع'), findsWidgets);
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/tartil_screen.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
