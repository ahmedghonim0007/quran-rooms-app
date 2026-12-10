import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/ayah_reciters.dart';
import 'package:quran_rooms/data.dart' show Track;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/story_player.dart';
import 'package:quran_rooms/story_reciter.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The player itself on anbiya-adam: the narration stops at the slot and the queue
/// that takes over is the chosen reciter's own files, not the recorded
/// recitation and not the default voice.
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

  testWidgets('anbiya-adam hands its recitation to the chosen reciter', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    late Story story;
    late StoryScript script;
    await tester.runAsync(() async {
      await StoryFeed.load();
      story = StoryFeed.episodes.value.firstWhere((e) => e.id == 'anbiya-adam');
      await EpisodeReciter.choose(
          kAyahReciters.firstWhere((r) => r.folder == 'Husary_128kbps'));
      script = await StoryScript.load(story);
    });
    final slot = script.recitations.first;
    expect(slot.surah, 2);

    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: StoryPlayerPage(story: story),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      });
      await tester.pump(const Duration(milliseconds: 60));
    }

    // The narration reaches the slot, with the player playing it.
    app.audio.track = Track(story.audioUrl, 'قصص الأنبياء', story.episode);
    app.audio.position = slot.start;
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 140));
    }

    expect(app.audio.tracks, isNotEmpty);
    expect(app.audio.tracks.first.url,
        'https://everyayah.com/data/Husary_128kbps/002030.mp3');
    expect(app.audio.tracks.first.sub, 'محمود خليل الحصري · مرتل');
    expect(app.audio.tracks.first.url.contains('Abdul_Basit'), isFalse);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
