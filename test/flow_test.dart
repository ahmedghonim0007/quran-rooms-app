import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart' show kSurahsVowelled;
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show AppNavBar;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The reading page is one column: it scrolls the whole surah from its first
/// ayah to its last, and it stops at the end instead of running into the surah
/// after it. The index is how he moves to another page.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot(WidgetTester tester, int page) async {
    i18n.gLang = 'ar';
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': page});
    await SharedPreferences.getInstance();

    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'ivory');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: Scaffold(
        backgroundColor: pal.bg,
        extendBody: true,
        body: Material(
          color: Colors.transparent,
          child: const SafeArea(bottom: false, child: MushafTab()),
        ),
        bottomNavigationBar: AppNavBar(p: pal, tab: 1, onTap: (_) {}),
      ),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  testWidgets('the column scrolls down the surah', (tester) async {
    await boot(tester, 50);
    final sc = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final before = sc.position.pixels;
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -420));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    final after = sc.position.pixels;
    // ignore: avoid_print
    print('scroll $before -> $after of ${sc.position.maxScrollExtent}');
    expect(after, greaterThan(before + 200), reason: 'the column moved down under the finger');
    expect(tester.takeException(), isNull);
  });

  testWidgets('the column stops at the last ayah of the surah', (tester) async {
    await boot(tester, 50);
    final sc = tester.state<ScrollableState>(find.byType(Scrollable).first);
    // The surah the page opens in is آل عمران, and its column is long.
    expect(find.text(kSurahsVowelled[2]), findsWidgets);
    sc.position.jumpTo(sc.position.maxScrollExtent);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(sc.position.pixels, equals(sc.position.maxScrollExtent));
    // Pulling past the end does not carry him into the next surah.
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(sc.position.pixels, equals(sc.position.maxScrollExtent));
    expect(find.text(kSurahsVowelled[2]), findsWidgets, reason: 'still the same surah at the end');
    expect(tester.takeException(), isNull);
  });
}
