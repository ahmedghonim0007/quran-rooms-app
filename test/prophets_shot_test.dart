import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/prophets.dart';
import 'package:quran_rooms/prophets_view.dart';
import 'package:quran_rooms/story_covers.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/stories_view.dart';
import 'package:quran_rooms/story_reciter.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The stories section as it now opens: the prophets' page, the Prophet's own
/// list, and the round door in the Quran page's bar.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // No audio engine in a widget test: the channel answers instead of throwing,
  // so a bar tap or a mode toggle can be drawn without a plugin behind it.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.ryanheise.just_audio.methods'),
    (call) async => <String, dynamic>{},
  );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.ryanheise.just_audio.events'),
    (call) async => null,
  );
  SharedPreferences.setMockInitialValues(<String, Object>{});

  Future<void> fonts() async {
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    final rb = File('/tmp/mixed.ttf');
    if (rb.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(rb.readAsBytesSync())));
      await l.load();
    }
    final amiri = File('assets/fonts/Amiri-Regular.ttf');
    if (amiri.existsSync()) {
      final l = FontLoader('AmiriText')..addFont(Future.value(ByteData.sublistView(amiri.readAsBytesSync())));
      await l.load();
    }
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      final l = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync())));
      await l.load();
    }
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
  }

  /// Asset images decode on a real event loop, so the frames pumped inside a
  /// test never show them. Warm them first, or the render is all empty wells.
  Future<void> warm(WidgetTester tester, BuildContext context, List<String> paths) async {
    await tester.runAsync(() async {
      for (final p in paths) {
        await precacheImage(AssetImage(p), context);
      }
    });
  }

  Future<void> shot(WidgetTester tester, GlobalKey key, String path) async {
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      return d!.buffer.asUint8List();
    });
    File(path).writeAsBytesSync(png!);
    // ignore: avoid_print
    print('SHOT $path ${png.length} bytes');
  }

  testWidgets('prophets page', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async => StoryFeed.load());
    // Tall enough for the whole catalogue, so the last rows can be looked at.
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: const ProphetsPage(),
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(padding: const EdgeInsets.only(top: 46, bottom: 34)),
          child: Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ),
    ));
    await warm(tester, key.currentContext!, <String>[
      'assets/stories/pattern.png',
      'assets/stories/prophets/p00-icon.jpg',
      for (final p in kProphets) prophetImage(p.name),
    ]);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await shot(tester, key, '/downloads/prophets_393.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('seerah list', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async => StoryFeed.load());
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: const StoryListPage(autoPlay: false),
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(padding: const EdgeInsets.only(top: 46, bottom: 34)),
          child: Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ),
    ));
    await warm(tester, key.currentContext!, <String>[
      'assets/stories/pattern.png',
      for (final e in StoryFeed.episodes.value) storyCover(e),
    ]);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await shot(tester, key, '/downloads/seerah_393.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('seerah player bar', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async => StoryFeed.load());
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: const StoryListPage(autoPlay: false),
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(padding: const EdgeInsets.only(top: 46, bottom: 34)),
          child: Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ),
    ));
    await warm(tester, key.currentContext!, <String>[
      'assets/stories/pattern.png',
      for (final e in StoryFeed.episodes.value) storyCover(e),
    ]);
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    // Open the first episode's player, then put the voice a little way in so the
    // bar has a filled part to look at.
    final plays = find.byIcon(Icons.play_arrow_rounded);
    expect(plays, findsWidgets);
    await tester.tap(plays.at(1));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    final bar = find.byKey(const ValueKey('story-bar'));
    expect(bar, findsOneWidget);
    final r = tester.getRect(bar);
    await tester.tapAt(Offset(r.left + r.width * 0.42, r.center.dy));
    // One frame, before the audio engine reports a position, so the bar is drawn
    // at the point he pressed. The engine owns the real position on the phone.
    await tester.pump();
    await shot(tester, key, '/downloads/seerah_player_393.png');
    // Both modes on: repeat wins when an episode ends, and the buttons show it.
    await tester.tap(find.byIcon(Icons.repeat_rounded));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.shuffle_rounded));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await shot(tester, key, '/downloads/seerah_player_modes_393.png');
    // The two modes are remembered on the phone, not just held in this screen.
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('story_loop'), isTrue);
    expect(prefs.getBool('story_shuffle'), isTrue);
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('the reciter sheet', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B1512),
          body: const StoryReciterSheet(),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await shot(tester, key, '/downloads/reciter_sheet_393.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('the Quran page and its new door', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 2});
    app.prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Scaffold(
          backgroundColor: pal.bg,
          body: Material(color: Colors.transparent, child: const SafeArea(bottom: false, child: MushafTab())),
        ),
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(c).copyWith(padding: const EdgeInsets.only(top: 46, bottom: 34)),
          child: Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ),
    ));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await shot(tester, key, '/downloads/mushaf_head_393.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('each prophet gets his own list', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async => StoryFeed.load());
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const StoryListPage(autoPlay: false, prophet: 'آدم'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    // Adam's pilot is his own episode; the seerah is not on his page.
    expect(find.text('آدم'), findsOneWidget);
    expect(find.text('جزيرة العرب قبل البعثة'), findsNothing);
    expect(find.textContaining('لا توجد حلقات'), findsNothing);
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('a prophet with no episodes says so', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    await tester.runAsync(() async => StoryFeed.load());
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      home: const StoryListPage(autoPlay: false, prophet: 'نوح'),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    expect(find.text('لا توجد حلقات بعد'), findsOneWidget);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
