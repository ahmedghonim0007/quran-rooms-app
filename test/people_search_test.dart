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

/// The fields a row of each list is matched on, kept in one place so the test
/// checks the same thing the page does.
List<String?> _adhanFields(Muezzin m) => [m.name, m.sub, for (final x in m.tracks) x.title, for (final x in m.tracks) x.alias];
List<String?> _ibtihalFields(Mubtahil m) => [m.name, m.sub, for (final x in m.tracks) x.title, for (final x in m.tracks) x.alias];

void main() {
  setUpAll(() async {
    await _font('Roboto', <String>['/tmp/mixed.ttf']);
    await _font('MaterialIcons', <String>['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']);
  });

  test('spelling folds the way people type', () {
    expect(normAr('أَغِيبُ'), 'اغيب');
    expect(normAr('إلهي'), 'الهي');
    expect(normAr('آخذ'), 'اخذ');
    expect(normAr('نقشبندى'), 'نقشبندي');
    expect(normAr('مكة'), 'مكه');
    expect(normAr('عبد الرحمن'), 'عبدالرحمن');
    expect(normAr('  عبد   الرحمن '), 'عبدالرحمن');
  });

  test('the mosque line finds a muezzin, not only his name', () {
    final makkah = kMuezzinin.where((m) => searchHit('الحرم المكي', _adhanFields(m))).toList();
    final bySub = kMuezzinin.where((m) => m.sub.contains('الحرم المكي')).toList();
    expect(bySub, isNotEmpty);
    expect(makkah.map((m) => m.name).toSet(), containsAll(bySub.map((m) => m.name)));
    final quba = kMuezzinin.where((m) => searchHit('قباء', _adhanFields(m))).toList();
    expect(quba.map((m) => m.name), contains('عبدالمجيد السريحي'));
  });

  test('a piece\'s title finds the person who recites it', () {
    final taha = kMubtahilin.firstWhere((m) => m.name == 'طه الفشني');
    final title = taha.tracks.first.title;
    final hits = kMubtahilin.where((m) => searchHit(title, _ibtihalFields(m))).toList();
    expect(hits.map((m) => m.name), contains('طه الفشني'));
  });

  test('spelling variants still find the name', () {
    // Typed without the hamza, the way people type it: «احمد» finds «أحمد».
    final plain = kQurraLocal.where((m) => searchHit('احمد نعينع', [m.name, m.sub])).toList();
    expect(plain.map((m) => m.name), contains('أحمد نعينع'));
    final withYa = kMuezzinin.where((m) => searchHit('نقشبندى', _adhanFields(m))).toList();
    expect(withYa.map((m) => m.name), contains('سيد النقشبندي'));
  });

  test('an empty box keeps everyone', () {
    expect(kMuezzinin.every((m) => searchHit('', _adhanFields(m))), isTrue);
  });

  testWidgets('the adhan track list has a search box that filters', (tester) async {
    gLang = 'ar';
    await tester.binding.setSurfaceSize(const Size(380, 700));
    final tracks = <Track>[
      const Track('https://example.com/1.mp3', 'أذان الفجر', 'الشيخ نايف فيده'),
      const Track('https://example.com/2.mp3', 'أذان المغرب', 'الشيخ نايف فيده'),
    ];
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes[0]),
      home: TrackListPage(title: 'الشيخ نايف فيده', sub: 'الحرم المكي', tracks: tracks, unit: 'أذان'),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('أذان الفجر'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'المغرب');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('أذان المغرب'), findsOneWidget);
    expect(find.text('أذان الفجر'), findsNothing);
  });
}
