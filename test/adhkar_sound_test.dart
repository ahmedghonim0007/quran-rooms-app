import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhkar.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/ui_sound.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A counted dhikr is heard: a tick for each one, and a different sound when
/// the list is finished. The screen also opens silent.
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
    UiSound.i.lastAsked = null;
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: AdhkarListPage(listId: id),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    // The list is read from the bundle, which needs a real event loop.
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 400));
    });
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  testWidgets('one dhikr of a longer list ticks', (tester) async {
    // حصن المسلم · دخول الخلاء والخروج منه: two dhikrs.
    await open(tester, 'khala');
    // «اضغط للعد» sits inside the row, so tapping it is tapping the dhikr.
    expect(find.text('اضغط للعد'), findsWidgets);
    await tester.tap(find.text('اضغط للعد').first);
    await tester.pump(const Duration(milliseconds: 120));
    expect(UiSound.i.lastAsked, 'assets/sfx/tick.wav');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('the last dhikr of a list completes', (tester) async {
    // حصن المسلم · أذكار الوضوء: one dhikr, so the first tap finishes the list.
    await open(tester, 'wudu');
    expect(find.text('اضغط للعد'), findsWidgets);
    await tester.tap(find.text('اضغط للعد').first);
    await tester.pump(const Duration(milliseconds: 120));
    expect(UiSound.i.lastAsked, 'assets/sfx/complete.wav');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
