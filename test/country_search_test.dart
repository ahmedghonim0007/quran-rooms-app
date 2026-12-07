import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/countries.dart';
import 'package:quran_rooms/langs.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> boot() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  app.prefs = await SharedPreferences.getInstance();
}

Widget wrap(Widget child) => MaterialApp(
      theme: buildTheme(kPalettes[0]),
      home: child,
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('no Hebrew in the language list, and every country but Israel', () {
    expect(kLangs.any((l) => l.code == 'he' || l.code == 'iw'), isFalse);
    expect(kLangs.any((l) => l.ar.contains('العبرية')), isFalse);
    expect(kCountries.any((c) => c.code == 'IL'), isFalse);
    expect(kCountries.any((c) => c.name.contains('إسرائيل')), isFalse);
    expect(kLangs.length, greaterThan(100));
    expect(kCountries.length, greaterThan(150));
  });

  testWidgets('country picker has a search box that filters by Arabic and English', (tester) async {
    await boot();
    await tester.pumpWidget(wrap(const app.CountryPage(pick: true)));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget, reason: 'the country screen must have a search field');

    // Arabic UI: typing English still finds the country, shown in Arabic
    await tester.enterText(find.byType(TextField), 'egy');
    await tester.pumpAndSettle();
    expect(find.text('مصر'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'السعود');
    await tester.pumpAndSettle();
    expect(find.text('السعودية'), findsWidgets);

    // English UI: same search, shown in English
    i18n.gLang = 'en';
    await tester.pumpWidget(wrap(const app.CountryPage(pick: true)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'egy');
    await tester.pumpAndSettle();
    expect(find.text('Egypt'), findsWidgets);
    i18n.gLang = 'ar';
  });

  testWidgets('language screen has a search box that filters by Arabic and English', (tester) async {
    await boot();
    await tester.pumpWidget(wrap(const app.LangPage()));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget, reason: 'the language screen must have a search field');

    await tester.enterText(find.byType(TextField), 'fren');
    await tester.pumpAndSettle();
    expect(find.text('French'), findsWidgets);

    await tester.enterText(find.byType(TextField), 'الفرنسية');
    await tester.pumpAndSettle();
    expect(find.text('الفرنسية'), findsWidgets);
  });

  testWidgets('English lists are sorted A to Z by the English name', (tester) async {
    await boot();
    i18n.gLang = 'en';
    final list = app.sortedCountries.take(5).map((c) => c.nameEn).toList();
    expect(list, equals([...list]..sort()));
    expect(app.sortedCountries.first.nameEn.toLowerCase().startsWith('a'), isTrue);
    i18n.gLang = 'ar';
  });
}
