import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/account_page.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
    'Roboto': '/tmp/mixed.ttf',
    'MaterialIcons': 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await rb.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _app(Widget home, Pal pal) {
  final b = buildTheme(pal);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo')),
    locale: const Locale('ar'),
    home: home,
    builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
  );
}

Future<void> _open(WidgetTester tester, GlobalKey key, Pal pal) async {
  tester.view.physicalSize = const Size(393 * 3, 820 * 3);
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(const AccountPage(), pal)));
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    i18n.gLang = 'ar';
    AccountPage.debugOpenCode = false;
  });

  testWidgets('the account screen, signed out', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    app.prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();
    await _open(tester, key, pal);
    await _shot(tester, key, 'acc_start');
  });

  testWidgets('the account screen, waiting for the code', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    app.prefs = await SharedPreferences.getInstance();
    AccountPage.debugOpenCode = true;
    final key = GlobalKey();
    await _open(tester, key, pal);
    await _shot(tester, key, 'acc_code');
  });

  testWidgets('the account screen, signed in', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'acc_email': 'ahmed@example.com',
      'acc_token': 'tok',
    });
    app.prefs = await SharedPreferences.getInstance();
    final key = GlobalKey();
    await _open(tester, key, pal);
    await _shot(tester, key, 'acc_in');
  });
}
