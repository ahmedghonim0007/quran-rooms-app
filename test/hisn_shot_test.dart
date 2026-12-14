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

Widget _wrap(GlobalKey key, Widget child) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
        locale: const Locale('ar'),
        home: child,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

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

  testWidgets('hisn hub', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
    });
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const AdhkarPage()));
    for (var round = 0; round < 6; round++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 90));
      }
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    // ignore: avoid_print
    print('HUB spinner=${find.byType(CircularProgressIndicator).evaluate().length} texts=${find.byType(Text).evaluate().length}');
    await _shot(tester, key, '/downloads/hisn_hub.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('hisn ruqya chapter', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
    });
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const AdhkarListPage(listId: 'ch133')));
    for (var round = 0; round < 6; round++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 90));
      }
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await _shot(tester, key, '/downloads/hisn_ruqya.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('hisn chapter with virtue', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
    });
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    // Chapter 75 is one of the twelve that carry a reward.
    await tester.pumpWidget(_wrap(key, const AdhkarListPage(listId: 'ch27')));
    for (var round = 0; round < 6; round++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 90));
      }
      if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    // ignore: avoid_print
    print('CH27 spinner=${find.byType(CircularProgressIndicator).evaluate().length} texts=${find.byType(Text).evaluate().length}');
    await _shot(tester, key, '/downloads/hisn_ch27.png');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
