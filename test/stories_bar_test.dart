import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart' show Track;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/stories.dart' show storiesOpen;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The Quran player's bar has no place in the stories section: while a stories
/// screen is open it draws nothing at all, and the episode's own player is the
/// only one there.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.ryanheise.just_audio.methods'),
    (call) async => <String, dynamic>{},
  );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.ryanheise.just_audio.events'),
    (call) async => null,
  );

  testWidgets('the bar stays out of the stories section', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    app.audio.track = const Track('https://example.test/001.mp3', 'سورة الفاتحة', 'عبدالباسط عبدالصمد');

    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: const Scaffold(bottomNavigationBar: SafeArea(child: app.MiniPlayer())),
    ));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('سورة الفاتحة'), findsOneWidget);

    storiesOpen.value = 1;
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('سورة الفاتحة'), findsNothing);

    storiesOpen.value = 0;
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('سورة الفاتحة'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
