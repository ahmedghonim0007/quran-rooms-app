import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart' show Track;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/story_player.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// An episode plays its own recording from the first second to the last: the
/// ayah stretches inside it are the narrator's own recitation, nothing pauses
/// the player, and nothing is fetched while he listens.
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

  setUp(() {
    SharedPreferences.resetStatic();
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> settle(WidgetTester tester, int rounds) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the episode is its own recording, and nothing takes it away', (tester) async {
    await tester.runAsync(() async => StoryFeed.load());
    for (final id in <String>['seerah-45', 'anbiya-adam']) {
      final story = StoryFeed.episodes.value.firstWhere((s) => s.id == id);
      final script = await StoryScript.load(story);
      expect(script.recitations, isNotEmpty, reason: id);
      final slot = script.recitations.first;

      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'emerald')),
        home: StoryPlayerPage(key: ValueKey<String>(id), story: story, autoPlay: true),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ));
      await settle(tester, 6);

      // The narration reaches the ayah and keeps going: the queue is the
      // episode itself, one file, and no other voice is ever put in it.
      app.audio.track = Track(story.audioUrl, 'قصص الأنبياء', story.episode);
      app.audio.position = slot.start;
      await settle(tester, 20);

      expect(app.audio.tracks.length, 1, reason: '$id: something else was queued');
      expect(app.audio.tracks.first.url, story.audioUrl, reason: '$id: the queue changed');
      expect(app.audio.track?.url, story.audioUrl, reason: '$id: the episode lost the player');
      expect(app.audio.tracks.any((t) => t.url.contains('everyayah')), isFalse,
          reason: '$id: a streamed recitation was queued');

      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester, 3);
    }
  }, timeout: const Timeout(Duration(seconds: 120)));
}
