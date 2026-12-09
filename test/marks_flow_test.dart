import 'dart:io';

import 'package:flutter/material.dart';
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

/// A colour mark answers on the press: one tap on an ayah brings the colours
/// up, one tap on a colour puts it on the ayah, the tick moves on that same
/// tap, and the column is handed the mark so it paints it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> boot(WidgetTester tester, {int page = 50}) async {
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
    await AyahMarks.i.load();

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

  testWidgets('a single tap opens the colours and one tap puts one on the ayah',
      (tester) async {
    await boot(tester);
    expect(find.byType(SurahFlow), findsOneWidget);

    // One tap on the column, no hold.
    await tester.tapAt(const Offset(196, 430));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    expect(find.text(i18n.t('علامة الحفظ')), findsOneWidget);
    final dots = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byWidgetPredicate(
        (w) => w is InkWell && w.customBorder is CircleBorder,
      ),
    );
    expect(dots, findsNWidgets(kAyahColours.length));

    // The third colour, one tap.
    await tester.tap(dots.at(2));
    await tester.pump();

    final marks = AyahMarks.i.all;
    expect(marks.length, 1);
    expect(marks.first.colour, 2);
    // The tick moved on the same tap, without the sheet being reopened.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);

    // Out of the way, and the column is handed the mark to paint.
    await tester.tapAt(const Offset(196, 60));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final flow = tester.widget<SurahFlow>(find.byType(SurahFlow));
    expect(flow.marks.isNotEmpty, isTrue);
    expect(flow.marks[marks.first.ayah], kAyahColours[2]);

    // And «إزالة» clears it from the same bar.
    await tester.tapAt(const Offset(196, 430));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.tap(find.text(i18n.t('إزالة')));
    await tester.pump();
    expect(AyahMarks.i.all, isEmpty);
  });

  testWidgets('the long press still opens its sheet with the same colours',
      (tester) async {
    await boot(tester);
    final box = tester.getRect(find.byType(SurahFlow));
    await tester.longPressAt(Offset(box.center.dx, 430));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }

    // The full ayah sheet, with the colours row inside it.
    expect(find.text(i18n.t('علامة الحفظ')), findsOneWidget);
    final dots = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byWidgetPredicate(
        (w) => w is InkWell && w.customBorder is CircleBorder,
      ),
    );
    expect(dots, findsNWidgets(kAyahColours.length));

    await tester.tap(dots.at(5));
    await tester.pump();
    final marks = AyahMarks.i.all;
    expect(marks.length, 1);
    expect(marks.first.colour, 5);
    // The tick moved on the tap, with the sheet still open.
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    expect(find.text(i18n.t('إزالة')), findsOneWidget);
  });
}
