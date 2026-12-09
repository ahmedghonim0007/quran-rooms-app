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

/// Renders of the saved-ayah colours on the column and of the marks bar, at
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

  testWidgets('marks on the column', (tester) async {
    await boot(tester, night: false, theme: 'ivory');
    await settle(tester);
    await shot(tester, 'marks_words');

    // The bar, opened by a single tap on the column.
    await tester.tapAt(const Offset(196, 300));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await shot(tester, 'marks_bar');

    // Out of the way, then a tap on an ayah that is already saved: the tick and
    // «إزالة» must be there the moment the bar comes up.
    await tester.tapAt(const Offset(196, 20));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.text(i18n.t('علامة الحفظ')), findsNothing);
    await tester.tapAt(const Offset(200, 205));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    // ignore: avoid_print
    print('bar after saved-ayah tap: ${find.text(i18n.t('علامة الحفظ')).evaluate().length}');
    await shot(tester, 'marks_bar_saved');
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
  });
}
