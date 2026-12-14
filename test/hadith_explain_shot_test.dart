import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/hadith.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Hadith _load(int number, [String book = 'nawawi']) {
  final gz = File('assets/hadith/$book.json.gz').readAsBytesSync();
  final map = jsonDecode(utf8.decode(gzip.decode(gz))) as Map<String, dynamic>;
  final row = (map['hadiths'] as List).firstWhere((r) => (r as List)[0] == number) as List;
  String? explain;
  final ef = File('assets/hadith/$book.explain.json.gz');
  if (ef.existsSync()) {
    final em = jsonDecode(utf8.decode(gzip.decode(ef.readAsBytesSync()))) as Map<String, dynamic>;
    explain = em['$number'] as String?;
  }
  return Hadith(row[0] as int, row[1] as String, row[2] as String?, row[3] as String, explain: explain);
}

void main() {
  testWidgets('hadith page with explain', (tester) async {
    for (final e in {
      'Cairo': 'assets/fonts/Cairo-var.ttf',
      'Roboto': 'assets/fonts/Cairo-var.ttf',
      'AmiriText': 'assets/fonts/Amiri-Regular.ttf'
    }.entries) {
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
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 14, 20, 15));
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    for (final palKey in ['violet', 'ivory']) {
    final pal = kPalettes.firstWhere((p) => p.key == palKey);
    final book = kHadithBooks.firstWhere((b) => b.id == 'nawawi');
    final hadith = _load(1);
    expect(hadith.explain, isNotNull);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: HadithPage(book: book, hadith: hadith),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/hadith_explain_$palKey.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    for (var d = 0; d < 3; d++) {
      await tester.drag(find.byType(ListView).first, const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/hadith_explain_${palKey}_scrolled.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    }
  });

  testWidgets('riyadh hadith page with explain', (tester) async {
    for (final e in {
      'Cairo': 'assets/fonts/Cairo-var.ttf',
      'Roboto': 'assets/fonts/Cairo-var.ttf',
      'AmiriText': 'assets/fonts/Amiri-Regular.ttf'
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 14, 20, 15));
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final book = kHadithBooks.firstWhere((b) => b.id == 'riyadsalihin');
    final hadith = _load(54, 'riyadsalihin');
    expect(hadith.explain, isNotNull);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: HadithPage(book: book, hadith: hadith),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/riyadh_explain.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
