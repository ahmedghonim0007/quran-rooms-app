import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart' show Track;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/stories_view.dart';
import 'package:quran_rooms/story_player.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the episode player does when he moves around the app: it keeps playing
/// inside the section and inside another app, it stops on the app's own home
/// page, and the card there hands the episode back at the second it stopped.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Every call the engine receives, so "did it stop?" is a fact and not a
  /// guess: the voice is stopped only by an explicit pause.
  final calls = <String>[];

  void hookEngine() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('com.ryanheise.just_audio.methods'), (call) async {
      if (call.method == 'init') {
        final a = call.arguments;
        final id = a is Map ? a['id'] : null;
        if (id is String) {
          // The engine talks to a channel of its own per player.
          messenger.setMockMethodCallHandler(MethodChannel('com.ryanheise.just_audio.methods.$id'), (c) async {
            calls.add(c.method);
            return <String, dynamic>{};
          });
          messenger.setMockMethodCallHandler(MethodChannel('com.ryanheise.just_audio.events.$id'), (c) async => null);
          messenger.setMockMethodCallHandler(MethodChannel('com.ryanheise.just_audio.data.$id'), (c) async => null);
        }
      }
      return <String, dynamic>{};
    });
    messenger.setMockMethodCallHandler(const MethodChannel('com.ryanheise.just_audio.events'), (call) async => null);
  }

  setUpAll(hookEngine);
  setUp(() {
    calls.clear();
    // Each case starts on a phone that remembers nothing from the one before.
    SharedPreferences.resetStatic();
  });

  Future<void> loadFeed(WidgetTester tester) async {
    await tester.runAsync(() async {
      await StoryFeed.load();
    });
  }

  Future<void> settle(WidgetTester tester, int rounds) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      });
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Widget wrap(Widget child) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'emerald')),
        home: child,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      );

  /// The mocked engine never finishes a load, so the player's per-source
  /// ceilings are still ticking when the tree goes. Let them run out.
  Future<void> drain(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 30));
  }

  /// The row's own play button, not the card at the top of the page.
  Future<void> playRow(WidgetTester tester) async {
    final buttons = find.byIcon(Icons.play_arrow_rounded);
    expect(buttons, findsWidgets);
    await tester.tap(buttons.last);
    await tester.pump(const Duration(milliseconds: 120));
  }

  testWidgets('leaving the episode in the list does not stop the voice', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await loadFeed(tester);
    final story = StoryFeed.episodes.value.firstWhere((s) => s.prophets.contains('آدم'));
    await tester.pumpWidget(wrap(StoryListPage(prophet: story.prophets.first)));
    await settle(tester, 4);
    await playRow(tester);
    await settle(tester, 3);
    expect(calls.any((c) => c == 'load'), isTrue, reason: 'the episode never started: $calls');
    await drain(tester);

    // Out of the list, back up the prophets screens: the voice is not stopped.
    calls.clear();
    await tester.pumpWidget(wrap(const Scaffold(body: SizedBox.shrink())));
    await tester.pump(const Duration(milliseconds: 200));
    expect(calls.contains('pause'), isFalse, reason: 'the voice was stopped: $calls');
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('the home card hands the episode back where it stopped', (tester) async {
    final story = StoryFeed.episodes.value.isEmpty
        ? null
        : StoryFeed.episodes.value.firstWhere((s) => s.id == 'seerah-45');
    expect(story, isNotNull);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'last_track': '{"u":"${story!.audioUrl}","t":"قصص الأنبياء · ${story.title}","s":"قصص الأنبياء"}',
      'story_at_${story.id}': 96000,
    });
    await loadFeed(tester);
    await tester.pumpWidget(wrap(app.HomePage(go: (_) {})));
    await settle(tester, 6);
    expect(find.text('آخر حاجة سمعتها'), findsOneWidget);
    expect(find.text(story.title), findsWidgets);
    expect(find.textContaining('٠١:٣٦'), findsWidgets);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('coming back to the app\'s own home stops the voice and keeps its place', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await loadFeed(tester);
    final story = StoryFeed.episodes.value.firstWhere((s) => s.id == 'seerah-45');
    await tester.pumpWidget(wrap(const app.Shell()));
    await settle(tester, 6);

    // An episode is on, and he walks away to another tab.
    app.audio.track = Track(story.audioUrl, 'قصص الأنبياء', story.episode);
    app.audio.position = const Duration(seconds: 42);
    expect(find.text('حسابي'), findsWidgets);
    await tester.tap(find.text('حسابي').last);
    await settle(tester, 2);

    // Coming back to the app's own home: the place is written, then the voice
    // is stopped. The place is the one thing a paused track cannot show here.
    expect(find.text('الرئيسية'), findsWidgets);
    await tester.tap(find.text('الرئيسية').last);
    await settle(tester, 2);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('story_at_${story.id}'), 42000);
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('the card opens the episode it names, ready to carry on', (tester) async {
    final story = StoryFeed.episodes.value.firstWhere((s) => s.id == 'seerah-45');
    SharedPreferences.setMockInitialValues(<String, Object>{
      'last_track': '{"u":"${story.audioUrl}","t":"قصص الأنبياء · ${story.title}","s":"قصص الأنبياء"}',
      'story_at_${story.id}': 96000,
    });
    await loadFeed(tester);
    await tester.pumpWidget(wrap(app.HomePage(go: (_) {})));
    await settle(tester, 6);
    expect(find.text('آخر حاجة سمعتها'), findsOneWidget);
    // The whole card is the door, not only the round button.
    await tester.tap(find.text('آخر حاجة سمعتها'));
    await settle(tester, 2);
    await tester.tap(find.byIcon(Icons.play_arrow_rounded).last);
    await settle(tester, 6);
    expect(find.byType(StoryPlayerPage), findsOneWidget);
    expect(app.audio.track?.url, story.audioUrl);
    await drain(tester);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
