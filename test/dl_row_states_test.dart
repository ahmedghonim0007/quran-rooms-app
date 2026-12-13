import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:quran_rooms/main.dart' show DlRowButton;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The row of one track: an arrow, a ring, a check, and a bin that asks first.
void main() {
  testWidgets('a track goes arrow → check + bin, and the bin asks', (tester) async {
    final dir = Directory.systemTemp.createTempSync('dlrow');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    Dl.i.rootOverride = dir.path;
    await tester.runAsync(() => Dl.i.prime());

    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    Widget wrap() => MaterialApp(
          theme: buildTheme(pal),
          locale: const Locale('ar'),
          home: Scaffold(
            body: Center(
              child: DlRowButton(id: 'set', index: 0, items: const [DlItem('https://example.invalid/a.mp3', 'أ')]),
            ),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        );

    await tester.pumpWidget(wrap());
    await tester.pump();
    expect(find.byIcon(Icons.download_rounded), findsOneWidget, reason: 'nothing downloaded yet');

    // A file lands on the device the way a finished download leaves it.
    final setDir = Directory('${dir.path}/set')..createSync(recursive: true);
    File('${setDir.path}/000.mp3').writeAsBytesSync(List<int>.filled(8192, 7));
    Dl.i.tick.value++;
    await tester.pump();

    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget, reason: 'a check once it is here');
    expect(find.byIcon(Icons.delete_outline_rounded), findsOneWidget, reason: 'and a bin beside it');

    // The bin asks before it deletes, and "no" keeps the file.
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('حذف الملف؟'), findsOneWidget, reason: 'the question is asked');
    await tester.tap(find.text('لا، سيبه'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(File('${setDir.path}/000.mp3').existsSync(), isTrue, reason: 'nothing was deleted');

    // The question offers both answers.
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('نعم، احذفه'), findsOneWidget);
    expect(find.text('لا، سيبه'), findsOneWidget);
    dir.deleteSync(recursive: true);
  });
}
