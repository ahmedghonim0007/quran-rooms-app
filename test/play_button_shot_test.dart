import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart' show ProcessingState;
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/story_player.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The three states of the play button, drawn: idle, loading, and really
/// playing. The pause mark only appears in the third.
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

  Future<void> fonts() async {
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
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

  Future<void> settle(WidgetTester tester, int rounds) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the play button in its three states', (tester) async {
    i18n.gLang = 'ar';
    await fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.runAsync(() async => StoryFeed.load());
    final story = StoryFeed.episodes.value.firstWhere((s) => s.id == 'seerah-45');
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'emerald')),
        home: StoryPlayerPage(story: story),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await settle(tester, 6);

    // Idle: a play mark.
    await shot(tester, key, '/downloads/play_idle_393.png');

    // Asked for, still loading: a spinner.
    app.audio.playing = true;
    app.audio.loading = true;
    app.audio.processing = ProcessingState.loading;
    app.audio.notifyListeners();
    // Long enough for the spinner's arc to be drawn, not one frame of it.
    await settle(tester, 9);
    await shot(tester, key, '/downloads/play_loading_393.png');

    // Really playing: the pause mark.
    app.audio.loading = false;
    app.audio.processing = ProcessingState.ready;
    app.audio.notifyListeners();
    await settle(tester, 4);
    await shot(tester, key, '/downloads/play_playing_393.png');

    app.audio.playing = false;
    app.audio.notifyListeners();
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester, 2);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
