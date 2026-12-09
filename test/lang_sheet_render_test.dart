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

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _page(GlobalKey key, TextDirection dir) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[4]),
        home: const app.LangPage(),
        builder: (c, w) => Directionality(textDirection: dir, child: w!),
      ),
    );

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  testWidgets('the language sheet shows the languages that work', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;

    final key = GlobalKey();
    await tester.pumpWidget(_page(key, TextDirection.rtl));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pumpAndSettle();
    await _shot(tester, key, '/downloads/lang_ar.png');

    // The three Portuguese entries are really offered.
    await tester.enterText(find.byType(TextField), 'البرتغالية');
    await tester.pumpAndSettle();
    expect(find.text('البرتغالية'), findsOneWidget);
    expect(find.text('البرتغالية الأوروبية'), findsOneWidget);
    expect(find.text('البرتغالية البرازيلية'), findsOneWidget);
    await _shot(tester, key, '/downloads/lang_ar_pt.png');

    // Korean and Dutch are there; a language with no map is not.
    for (final name in ['الكورية', 'الهولندية']) {
      await tester.enterText(find.byType(TextField), name);
      await tester.pumpAndSettle();
      expect(find.text(name), findsWidgets, reason: name);
    }
    await tester.enterText(find.byType(TextField), 'البولندية');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);

    // And the same list in Brazilian Portuguese, to see the app's own words.
    i18n.gLang = 'pt_BR';
    final key2 = GlobalKey();
    await tester.pumpWidget(_page(key2, TextDirection.ltr));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pumpAndSettle();
    await _shot(tester, key2, '/downloads/lang_ptbr.png');
    expect(find.text('Idioma do app'), findsOneWidget);
    i18n.gLang = 'ar';
  });
}
