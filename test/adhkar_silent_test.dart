import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhkar.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A list opens with no voice over it: whatever the adhkar was playing stops
/// the moment the screen is there, and nothing is heard until the play button.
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

  Future<void> open(WidgetTester tester, String id) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: AdhkarListPage(listId: id),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('the list opens silent', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // Something from the adhkar was already running when the list is opened.
    // Something from the adhkar is in the player as the list opens.
    app.audio.track = const Track('asset:assets/adhkar/jibril_sabah.mp3', 'أذكار الصباح', '1/18');
    app.audio.tracks = const <Track>[
      Track('asset:assets/adhkar/jibril_sabah.mp3', 'أذكار الصباح', '1/18'),
    ];
    expect(app.audio.track, isNotNull);
    await open(tester, 'khala');
    expect(app.audio.track, isNull);
    // The engine never answers in a test, so the half-finished stop is cleared
    // here instead of leaking into the next screen.
    app.audio.track = null;
    app.audio.tracks = const <Track>[];
  }, timeout: const Timeout(Duration(seconds: 90)));
}
