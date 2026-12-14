import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhkar.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

const String _cairo =
    '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

String get _stamp {
  final d = DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

void main() {
  setUpAll(() async {
    for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final ic = File(f);
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  testWidgets('reset returns counters and scroll', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
      'adhkar_v1_morning': jsonEncode({
        'stamp': _stamp,
        'counts': {'morning_01': 1, 'morning_02': 3, 'morning_03': 1, 'morning_04': 1}
      }),
    });
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
        locale: const Locale('ar'),
        home: const AdhkarListPage(listId: 'morning'),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    // Count the first dhikr twice by tapping its card, the way he does.
    await tester.tapAt(const Offset(200, 480));
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tapAt(const Offset(200, 480));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    // ignore: avoid_print
    print('BEFORE counters: ${find.textContaining('/').evaluate().map((e) => (e.widget as Text).data).take(3).toList()}');
    await _shot(tester, key, '/downloads/reset_before.png');

    // He is halfway down the list.
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await _shot(tester, key, '/downloads/reset_scrolled.png');

    await tester.tap(find.byIcon(Icons.replay_rounded));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/reset_after.png');
    final prefs = await SharedPreferences.getInstance();
    // ignore: avoid_print
    print('AFTER counters: ${find.textContaining('/').evaluate().map((e) => (e.widget as Text).data).take(3).toList()}');
    // ignore: avoid_print
    print('RESET saved: ${prefs.getString('adhkar_v1_morning')}');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
