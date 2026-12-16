import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_flow.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tartil_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The three states on one page: green for what he said right, amber for a word
/// said with a mistake, red for a word he skipped. Then the same page hidden,
/// with the words coming back one at a time as he recites.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      final l = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync())));
      await l.load();
    }
  }

  testWidgets('three states and the hidden page', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 106});
    await SharedPreferences.getInstance();
    final q = QuranText.instance!;
    const page = 106;
    final words = tartilPageWords(<({String ref, String text})>[
      for (final a in q.page(page)) (ref: '${a.surah}:${a.number}', text: a.text),
    ]);
    final said = <String>{for (final w in words.take(6)) w.key};
    final flagged = <String>{words[7].key};
    final missed = <String>{words[6].key, words[8].key};

    Future<void> shot(String name, Widget sheet) async {
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final pal = kPalettes.firstWhere((p) => p.key == 'calm');
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal).copyWith(
            textTheme: buildTheme(pal).textTheme.apply(fontFamily: 'Cairo'),
          ),
          home: Material(color: pal.bg, child: SafeArea(child: sheet)),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      for (var i = 0; i < 26; i++) {
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }

    await shot(
      'tartil_three_states',
      MushafSheet(
        page: page,
        quran: q,
        saidWords: said,
        redWords: flagged,
        missedWords: missed,
      ),
    );
    await shot(
      'tartil_hidden',
      MushafSheet(
        page: page,
        quran: q,
        saidWords: said,
        redWords: flagged,
        missedWords: missed,
        hideWords: true,
        revealed: <String>{...said, ...flagged, ...missed},
      ),
    );
  });

  // Exactly what he saw at 10:26pm: one word heard, the page still hidden.
  testWidgets('one word heard on the hidden page', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 16});
    await SharedPreferences.getInstance();
    final q = QuranText.instance!;
    const page = 16;
    final words = tartilPageWords(<({String ref, String text})>[
      for (final a in q.page(page)) (ref: '${a.surah}:${a.number}', text: a.text),
    ]);
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal).copyWith(
          textTheme: buildTheme(pal).textTheme.apply(fontFamily: 'Cairo'),
        ),
        home: Material(
          color: pal.bg,
          child: SafeArea(
            child: MushafSheet(
              page: page,
              quran: q,
              saidWords: <String>{words.first.key},
              hideWords: true,
              revealed: <String>{words.first.key},
            ),
          ),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/tartil_one_word.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    expect(find.byType(MushafSheet), findsOneWidget);
  });
}
