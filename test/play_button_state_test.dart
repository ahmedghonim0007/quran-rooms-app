import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/story_player.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The play button tells the truth: it is a play mark until the voice is really
/// running, a spinner while the file is still getting ready, and a pause mark
/// only while he is actually hearing it. Never on the tap alone.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messengers = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final codec = StandardMethodCodec();
  String? engineChannel;

  void state({required bool playing, required int processing}) {
    final ch = engineChannel;
    if (ch == null) return;
    messengers.handlePlatformMessage(
      ch,
      codec.encodeSuccessEnvelope(<String, dynamic>{
        'processingState': processing,
        'updateTime': 0,
        'updatePosition': 0,
        'bufferedPosition': 0,
        'icyMetadata': null,
        'duration': 548803000,
        'currentIndex': 0,
        'androidAudioSessionId': null,
        'playing': playing,
      }),
      (_) {},
    );
  }

  setUpAll(() {
    messengers.setMockMethodCallHandler(const MethodChannel('com.ryanheise.just_audio.methods'), (c) async {
      if (c.method == 'init') {
        final a = c.arguments;
        final id = a is Map ? a['id'] : null;
        if (id is String) {
          engineChannel = 'com.ryanheise.just_audio.events.$id';
          messengers.setMockMethodCallHandler(MethodChannel(engineChannel!), (x) async => null);
          messengers.setMockMethodCallHandler(MethodChannel('com.ryanheise.just_audio.data.$id'), (x) async => null);
          messengers.setMockMethodCallHandler(MethodChannel('com.ryanheise.just_audio.methods.$id'), (x) async {
            return <String, dynamic>{};
          });
        }
      }
      return <String, dynamic>{};
    });
    messengers.setMockMethodCallHandler(const MethodChannel('com.ryanheise.just_audio.events'), (c) async => null);
  });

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

  testWidgets('the mark follows the voice, not the tap', (tester) async {
    await tester.runAsync(() async => StoryFeed.load());
    final story = StoryFeed.episodes.value.firstWhere((s) => s.id == 'seerah-45');
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'emerald')),
      home: StoryPlayerPage(story: story),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    await settle(tester, 4);

    // Nothing has been asked for yet: a play mark.
    expect(find.byIcon(Icons.play_arrow_rounded), findsWidgets);
    expect(find.byIcon(Icons.pause_rounded), findsNothing);

    // Play was asked for and the file is still loading: a spinner, never a
    // pause mark.
    app.audio.playing = true;
    app.audio.loading = true;
    app.audio.processing = ProcessingState.loading;
    app.audio.notifyListeners();
    await settle(tester, 4);
    expect(app.audio.playing, isTrue, reason: 'the engine reports the intent');
    expect(app.audio.audible, isFalse, reason: 'nothing is heard yet');
    expect(find.byIcon(Icons.pause_rounded), findsNothing,
        reason: 'the pause mark came before the voice');
    expect(find.byType(CircularProgressIndicator), findsWidgets,
        reason: 'a loading file must say so');

    // The engine is really playing a loaded stream: now the pause mark.
    app.audio.loading = false;
    app.audio.processing = ProcessingState.ready;
    app.audio.notifyListeners();
    await settle(tester, 4);
    expect(app.audio.audible, isTrue);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

    // Paused again: back to the play mark.
    app.audio.playing = false;
    app.audio.notifyListeners();
    await settle(tester, 4);
    expect(find.byIcon(Icons.play_arrow_rounded), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, 2);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
