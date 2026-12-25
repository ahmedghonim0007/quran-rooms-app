import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/main.dart' show ProfileSetupPage;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the signup page says what is still missing', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final pal = kPalettes.firstWhere((p) => p.key == 'ivory', orElse: () => kPalettes.first);
    await t.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(pal),
      home: const Directionality(textDirection: TextDirection.rtl, child: ProfileSetupPage()),
    ));
    await t.pump(const Duration(milliseconds: 300));
    // Nothing is filled in yet, so the page names the first thing it needs.
    expect(find.text('اكتب اسمك'), findsOneWidget);
    // The country the button needs is offered on the page now.
    expect(find.text('البلد'), findsOneWidget);
    expect(find.text('متابعة'), findsOneWidget);
  });
}
