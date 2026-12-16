import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/tartil_text.dart';
import 'package:quran_rooms/theme.dart';

/// The listening control as one round mic button, with the state line beside
/// it: closed, opening, and open with a live word count. Rendered on the calm
/// palette and on the navy one so the ring reads on both.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      final l = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync())));
      await l.load();
    }
  }

  testWidgets('the mic button, closed and open', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    tester.view.physicalSize = const Size(393 * 2, 420 * 2);
    tester.view.devicePixelRatio = 2;
    final grade = TartilGrade(
      said: <String>{for (var i = 0; i < 9; i++) 'w$i'},
      flagged: <String>{'x'},
      correct: 9,
      total: 15,
      reached: 10,
    );
    Widget row(Pal p) => Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            TartilBar(
              p: p,
              on: false,
              opening: false,
              grade: TartilGrade.empty,
              note: '',
              onStart: () {},
              onStop: () {},
            ),
            TartilBar(
              p: p,
              on: false,
              opening: true,
              grade: TartilGrade.empty,
              note: '',
              onStart: () {},
              onStop: () {},
            ),
            TartilBar(
              p: p,
              on: true,
              opening: false,
              grade: grade,
              note: '',
              heard: 12,
              onStart: () {},
              onStop: () {},
            ),
            TartilBar(
              p: p,
              on: false,
              opening: false,
              grade: grade,
              note: '',
              onStart: () {},
              onStop: () {},
            ),
          ],
        );
    final calm = kPalettes.firstWhere((p) => p.key == 'calm');
    final navy = kPalettes.firstWhere((p) => p.key == 'navy', orElse: () => calm);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(calm).copyWith(
          textTheme: buildTheme(calm).textTheme.apply(fontFamily: 'Cairo'),
        ),
        home: Material(
          color: calm.bg,
          child: SafeArea(
            child: Row(
              children: [
                Expanded(child: Center(child: row(calm))),
                Container(
                  color: navy.bg,
                  width: 180,
                  child: Center(child: row(navy)),
                ),
              ],
            ),
          ),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    expect(find.byIcon(Icons.mic_rounded), findsNWidgets(4));
    expect(find.byIcon(Icons.stop_rounded), findsNWidgets(2));
    
    expect(find.text('بسمع…'), findsNWidgets(2));
    expect(find.textContaining('سمعت'), findsNWidgets(2));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/mic_states.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
