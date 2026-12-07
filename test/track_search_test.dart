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

  testWidgets('search filters the tracks of one person', (tester) async {
    gLang = 'ar';
    await tester.binding.setSurfaceSize(const Size(380, 700));
    final tracks = <Track>[
      const Track('https://example.com/1.mp3', 'يا رب صل على الحبيب محمد', 'الشيخ محمد عمران'),
      const Track('https://example.com/2.mp3', 'أغيب وذو اللطائف لا يغيب', 'الشيخ سيد النقشبندي'),
      const Track('https://example.com/3.mp3', 'جل المنادي', 'الشيخ نصر الدين طوبار'),
    ];
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes[0]),
      home: TrackListPage(title: 'الشيخ نصر الدين طوبار', sub: 'ابتهالات', tracks: tracks),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('يا رب صل على الحبيب محمد'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'أغيب');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('أغيب وذو اللطائف لا يغيب'), findsOneWidget);
    expect(find.text('يا رب صل على الحبيب محمد'), findsNothing);

    await tester.enterText(find.byType(TextField), 'شيء غير موجود');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('أغيب وذو اللطائف لا يغيب'), findsNothing);
    expect(find.textContaining('لا نتائج'), findsOneWidget);
  });
}
