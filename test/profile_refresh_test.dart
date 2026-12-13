import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show ProfilePage;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the profile pulls to refresh', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'age': 19});
    app.prefs = await SharedPreferences.getInstance();
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(pal),
      locale: const Locale('ar'),
      home: const Scaffold(body: SafeArea(child: ProfilePage())),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    await tester.pump();
    expect(find.byType(RefreshIndicator), findsOneWidget);
    // Drag the list down far enough to arm the refresh, then let it run.
    await tester.fling(find.byType(ListView), const Offset(0, 320), 1200);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ProfilePage), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
