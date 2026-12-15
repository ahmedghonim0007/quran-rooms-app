import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_rooms/helps_store_page.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart';
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(
            Future.value(ByteData.sublistView(icon.readAsBytesSync())),
          ))
          .load();
    }
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      await (FontLoader('Cairo')..addFont(
            Future.value(ByteData.sublistView(cairo.readAsBytesSync())),
          ))
          .load();
    }
  });

  // The store tile on the home page must open the store, not stand there.
  testWidgets('the store tile opens the store', (tester) async {
    i18n.gLang = 'ar';
    StoryFeed.fetch = (Uri url) async => http.Response(
      File('assets/stories/episodes.json').readAsStringSync(),
      200,
    );
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    app.prefs = await SharedPreferences.getInstance();
    skyLight.value = const SkyLight(day: 0, warm: 0, arc: 0, at: null);
    tester.view.physicalSize = const Size(393 * 2, 2100 * 2);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(pal),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: HomePage(go: (_) {}),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    final label = find.text('متجر');
    expect(label, findsOneWidget);
    // The picture is the tap target; the word under it is a label.
    final tile = find
        .descendant(
          of: find.ancestor(of: label, matching: find.byType(Column)).first,
          matching: find.byType(InkWell),
        )
        .first;
    await tester.tap(tile);
    await tester.pump();
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(MainStorePage), findsOneWidget);
    expect(find.text('كروت المكالمات'), findsWidgets);
    // Let the story feed's own timer finish before the tree goes away.
    for (final secs in <int>[6, 21, 61, 121, 301, 601]) {
      await tester.pump(Duration(seconds: secs));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
