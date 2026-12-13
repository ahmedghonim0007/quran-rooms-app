import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/makhraj.dart';
import 'package:quran_rooms/makhraj_diagram.dart';
import 'package:quran_rooms/tajweed_view.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _frames(WidgetTester tester) async {
  for (var round = 0; round < 2; round++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
  }
}

Pal _pal(String key) => kPalettes.firstWhere((p) => p.key == key);

Widget _page(GlobalKey key, Pal p) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: const TajweedPage(),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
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
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'age': 19, 'gender': 'male', 'country': 'مصر'});
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 20, 30));
  });

  for (final k in ['violet', 'navy', 'sand', 'mono']) {
    testWidgets('tajweed page: $k', (tester) async {
      tester.view.physicalSize = const Size(1179, 2550);
      tester.view.devicePixelRatio = 3;
      final key = GlobalKey();
      await tester.pumpWidget(_page(key, _pal(k)));
      await _frames(tester);
      await tester.tap(find.text('مخارج الحروف'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      await _frames(tester);
      await _shot(tester, key, '/downloads/tajweed_$k.png');
    });
  }

  testWidgets('course tab', (tester) async {
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_page(key, _pal('violet')));
    await _frames(tester);
    await _shot(tester, key, '/downloads/tajweed_course.png');
  });

  testWidgets('letters sheet', (tester) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 2;
    final p = _pal('navy');
    final show = <String>['ق', 'ك', 'ج', 'ض', 'ل', 'ن', 'ث', 'ب'];
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ColoredBox(
            color: p.raised,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var r = 0; r < 2; r++)
                  Row(children: [
                    for (var c = 0; c < 4; c++)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(6),
                          child: Column(children: [
                            MakhrajDiagram(pose: makhrajOf(show[r * 4 + c]).pose, phase: .3, height: 120),
                            const SizedBox(height: 2),
                            Text('${show[r * 4 + c]} · ${makhrajOf(show[r * 4 + c]).name}',
                                style: TextStyle(fontSize: 11, color: p.text2, fontFamily: 'Cairo')),
                          ]),
                        ),
                      ),
                  ]),
              ]),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    await _shot(tester, key, '/downloads/makhraj_letters.png');
  });

  testWidgets('animation frames', (tester) async {
    tester.view.physicalSize = const Size(1179, 2900);
    tester.view.devicePixelRatio = 3;
    final dir = Directory('/downloads/tajweed_frames')..createSync(recursive: true);
    for (final f in dir.listSync()) {
      f.deleteSync();
    }
    final key = GlobalKey();
    await tester.pumpWidget(_page(key, _pal('violet')));
    await _frames(tester);
    await tester.tap(find.text('مخارج الحروف'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await _frames(tester);
    var n = 0;
    for (final letter in <String>['ل', 'ض', 'ق', 'ث', 'ب', 'ن']) {
      final chip = find.descendant(of: find.byType(Wrap), matching: find.text(letter));
      await tester.ensureVisible(chip);
      await tester.pump();
      await tester.tap(chip);
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 130));
        await _shot(tester, key, '${dir.path}/f_${n.toString().padLeft(3, '0')}.png');
        n++;
      }
    }
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 130));
      await _shot(tester, key, '${dir.path}/f_${n.toString().padLeft(3, '0')}.png');
      n++;
    }
  });
}
