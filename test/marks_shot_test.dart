import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/ayah_marks.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show AppNavBar;
import 'package:quran_rooms/mushaf_flow.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Renders of the saved-ayah colours on the column and of the page tap at
/// phone size, so they are looked at before anything is said about them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final key = GlobalKey();

  /// The wash is measured from each line's own ink, which happens off the
  /// frame: give it real time, then draw.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> boot(WidgetTester tester, {required bool night, required String theme}) async {
    i18n.gLang = 'ar';
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    final ui_ = File('/tmp/mixed.ttf');
    if (ui_.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(ui_.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{
      'ms_page': 50,
      'ms_night': night,
    });
    await SharedPreferences.getInstance();
    // Three saved ayahs in the surah the page opens in, three colours.
    await AyahMarks.i.save(3, 1, 0);
    await AyahMarks.i.save(3, 2, 2);
    await AyahMarks.i.save(3, 3, 4);

    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == theme);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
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
      ),
    ));
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  testWidgets('a tap toggles the two bars and brings up nothing else', (tester) async {
    await boot(tester, night: false, theme: 'ivory');
    await settle(tester);
    final before = mushafImmersive.value;
    await shot(tester, 'tap_state_0');

    // One plain tap on the page: both bars flip, and no colour strip appears.
    await tester.tapAt(const Offset(196, 300));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(mushafImmersive.value, !before);
    expect(find.text(i18n.t('علامة الحفظ')), findsNothing);
    await shot(tester, 'tap_state_1');

    // The bars stay as the tap left them: nothing goes away on its own.
    for (var i = 0; i < 140; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(mushafImmersive.value, !before);

    // A second tap puts them back exactly as they were.
    await tester.tapAt(const Offset(196, 300));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(mushafImmersive.value, before);
    expect(find.text(i18n.t('علامة الحفظ')), findsNothing);
    await shot(tester, 'tap_state_2');
  });

  testWidgets('marks one run per line', (tester) async {
    SurahFlow.marksPerWord = false;
    await boot(tester, night: false, theme: 'ivory');
    await settle(tester);
    await shot(tester, 'marks_line');
    SurahFlow.marksPerWord = true;
  });

  testWidgets('marks on the night column', (tester) async {
    await boot(tester, night: true, theme: 'ivory');
    await settle(tester);
    await shot(tester, 'marks_night');

    // The night page after one tap: the reciter bar comes back, nothing else.
    await tester.tapAt(const Offset(196, 300));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.text(i18n.t('علامة الحفظ')), findsNothing);
    await shot(tester, 'mushaf_night_tap');
  });
}
