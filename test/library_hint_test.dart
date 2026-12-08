import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/main.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _font(String family, List<String> paths) async {
  final loader = FontLoader(family);
  var any = false;
  for (final f in paths) {
    final file = File(f);
    if (!file.existsSync()) continue;
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    any = true;
  }
  if (any) await loader.load();
}

void main() {
  setUpAll(() async {
    await _font('Roboto', <String>['/tmp/mixed.ttf']);
    await _font('MaterialIcons', <String>['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']);
  });

  testWidgets('the search hint follows the library tab', (tester) async {
    gLang = 'ar';
    await tester.binding.setSurfaceSize(const Size(380, 700));
    await tester.pumpWidget(MaterialApp(theme: buildTheme(kPalettes[0]), home: const LibraryPage()));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('ابحث عن قارئ'), findsOneWidget);

    // A filter typed on one tab must not survive into the next one.
    await tester.enterText(find.byType(TextField), 'طوبار');
    await tester.pump(const Duration(milliseconds: 100));

    await tester.tap(find.text('الابتهالات'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('ابحث عن منشد'), findsOneWidget);
    expect(find.text('ابحث عن قارئ'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);

    await tester.tap(find.text('الأذان'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('ابحث عن مؤذن'), findsOneWidget);
    expect(find.text('ابحث عن منشد'), findsNothing);
  });

  testWidgets('the hint inside a person list names that person', (tester) async {
    gLang = 'ar';
    await tester.binding.setSurfaceSize(const Size(380, 700));
    const tracks = <Track>[Track('https://example.com/1.mp3', 'جل المنادي', 'الشيخ نصر الدين طوبار')];

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes[0]),
      home: const TrackListPage(title: 'الشيخ نصر الدين طوبار', sub: 'ابتهالات', tracks: tracks),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('ابحث في ابتهالات الشيخ نصر الدين طوبار'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes[0]),
      home: TrackListPage(title: 'محمود خليل الحصري', sub: 'مصحف مرتل', tracks: tracks, unit: t('تلاوة')),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('ابحث في تلاوات محمود خليل الحصري'), findsOneWidget);
  });

  testWidgets('the debug ribbon is off on the app root', (tester) async {
    gLang = 'ar';
    await tester.binding.setSurfaceSize(const Size(380, 700));
    await tester.pumpWidget(const App());
    await tester.pump(const Duration(milliseconds: 200));
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.debugShowCheckedModeBanner, isFalse);
  });
}
