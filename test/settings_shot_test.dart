import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    await (FontLoader(e.key)..addFont(
          Future.value(ByteData.sublistView(File(e.value).readAsBytesSync())),
        ))
        .load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync()))))
        .load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  testWidgets('the settings with the last-seen switch', (tester) async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد غنيم',
      'country': 'مصر',
      'gender': 'ذكر',
      'hide_last_seen': true,
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 760 * 3);
    tester.view.devicePixelRatio = 3;
    final b = buildTheme(pal);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo')),
          locale: const Locale('ar'),
          home: const app.SettingsPage(),
          builder: (c, w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    await tester.runAsync(() async {
      final rb =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await rb.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/settings_lastseen.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
