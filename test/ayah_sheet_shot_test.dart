import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/ayah_marks.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The ayah sheet: the tafsir, the translation, the repeat and the colour, all
/// on the ayah he long-pressed, without leaving the page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the ayah sheet at night', (tester) async {
    await shot(tester, 'calm', '/downloads/ayah_sheet.png', night: true);
  });

  testWidgets('the ayah sheet on paper', (tester) async {
    await shot(tester, 'ivory', '/downloads/ayah_sheet_light.png', night: false);
  });
}

Future<void> shot(
  WidgetTester tester,
  String palKey,
  String out, {
  bool all = true,
  bool night = false,
}) async {
  final key = GlobalKey();
  i18n.gLang = 'ar';
  await fonts();
  late QuranText quran;
  await tester.runAsync(() async {
    quran = await QuranText.load();
  });

  final tf = File('/tmp/tafsir_4_176.txt');
  final tafsir = tf.existsSync() ? tf.readAsStringSync().trim() : 'تفسير الآية.';
  SharedPreferences.setMockInitialValues(<String, Object>{
    'ts_page': 106,
    'tafsir_muyassar_v1': jsonEncode(<String, Object>{
      '4:176': <String, String>{
        't': tafsir,
        'at': DateTime.now().toIso8601String(),
      },
    }),
  });
  await SharedPreferences.getInstance();

  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  final app = kPalettes.firstWhere((p) => p.key == palKey);
  // The sheet wears the mushaf's colours, not the app's.
  final pal = night ? nightPaperPal(app) : paperPal(app);
  final theme = buildTheme(pal).copyWith(
    textTheme: buildTheme(pal).textTheme.apply(fontFamily: 'Cairo'),
  );
  await tester.pumpWidget(RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Scaffold(
        backgroundColor: pal.bg,
        body: Align(
          alignment: Alignment.bottomCenter,
          child: Container(
            decoration: BoxDecoration(
              color: pal.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: ayahSheetForShot(quran: quran, pal: pal),
          ),
        ),
      ),
      builder: (c, w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
    ),
  ));
  for (var i = 0; i < 40; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
  expect(find.text('التفسير الميسر'), findsOneWidget);
  expect(find.text('الترجمة'), findsOneWidget);
  expect(find.text('التكرار'), findsOneWidget);

  Future<void> save(String path) async {
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  await save(out);
  if (!all) return;

  // The other reading of the same ayah, one tap away.
  await tester.tap(find.text('الترجمة'));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
  await save(out.replaceAll('.png', '_trans.png'));

  // A colour saved on the ayah shows up here without closing the sheet.
  await tester.tap(find.text('التفسير الميسر'));
  await tester.runAsync(() => AyahMarks.i.save(4, 176, 3));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 30));
  }
  expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  expect(find.text('إزالة'), findsOneWidget);
  await save(out.replaceAll('.png', '_marked.png'));
}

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
