import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_pages.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A tap on a surah in the index takes him to that surah and leaves him in the
/// mushaf. The drawer is a local history entry, so a second pop would take the
/// reading screen with it, and the jump must not share the drawer's closing
/// frame or the column deadlocks.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a surah in the same range opens that surah', (tester) async {
    await _boot(tester, 370);
    expect(_pages(tester), contains(370), reason: 'he starts inside الشعراء');

    await tester.tap(find.byIcon(Icons.menu_rounded).first);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.text('الشعراء'), findsNothing, reason: 'the juz opens closed, so no surahs yet');
    await _openJuzOf(tester, 370);
    expect(find.text('الشعراء'), findsOneWidget, reason: 'the surahs of his juz are listed');

    await tester.tap(find.text('الشعراء'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull, reason: 'the jump does not throw');
    expect(find.byType(Drawer), findsNothing, reason: 'the index closes behind him');
    expect(find.byType(MushafTab), findsOneWidget, reason: 'he is still in the mushaf');
    expect(_pages(tester), contains(367), reason: 'الشعراء opens on page 367');
  }, timeout: const Timeout(Duration(seconds: 180)));

  testWidgets('a surah in another range lands too', (tester) async {
    await _boot(tester, 370);
    await tester.tap(find.byIcon(Icons.menu_rounded).first);
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await _openJuzOf(tester, 370);
    await tester.tap(find.text('النمل'));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull, reason: 'the jump does not throw');
    expect(find.byType(MushafTab), findsOneWidget, reason: 'he is still in the mushaf');
    expect(_pages(tester), contains(377), reason: 'النمل opens on page 377');
  }, timeout: const Timeout(Duration(seconds: 180)));
}

Future<void> _boot(WidgetTester tester, int page) async {
  i18n.gLang = 'ar';
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
    await l.load();
  }
  final rb = File('/tmp/mixed.ttf');
  if (rb.existsSync()) {
    final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(rb.readAsBytesSync())));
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
  app.prefs = await SharedPreferences.getInstance();
  app.themeIdx.value = 1;
  tester.view.physicalSize = const Size(540 * 2, 1160 * 2);
  tester.view.devicePixelRatio = 2;
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');
  await tester.pumpWidget(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(pal),
    home: Scaffold(
      backgroundColor: pal.bg,
      body: Material(color: Colors.transparent, child: const SafeArea(bottom: false, child: MushafTab())),
    ),
    builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
  ));
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

/// Opens the juz that holds [page]: every juz starts closed now, so the surah
/// list only appears once its juz is tapped.
Future<void> _openJuzOf(WidgetTester tester, int page) async {
  final juz = kPageJuz[page - 1];
  await tester.tap(find.text('الجزء ${arDigits(juz)}').first);
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 40));
  }
}

List<int> _pages(WidgetTester tester) =>
    tester.widgetList<MushafSheet>(find.byType(MushafSheet)).map((w) => w.page).toList();
