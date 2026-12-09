import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show AppNavBar, MiniPlayer, audio;
import 'package:quran_rooms/mushaf_flow.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The mushaf with the reciter bar and the mini player up: both are laid out
/// under the page, so the render must show every ayah clear of them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final key = GlobalKey();

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
    }
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  Future<void> boot(WidgetTester tester, {required bool night}) async {
    i18n.gLang = 'ar';
    for (final f in const ['assets/fonts/KFGQPCHafs.otf', 'assets/fonts/AmiriQuran.ttf']) {
      final b = File(f).readAsBytesSync();
      final fam = f.contains('KFGQPC') ? 'KFGQPCHafs' : 'AmiriQuran';
      final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
    final uiF = File('/tmp/mixed.ttf');
    if (uiF.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(uiF.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    await tester.runAsync(() async {
      await QuranText.load();
      await MushafLines.ensure();
    });
    SharedPreferences.setMockInitialValues(<String, Object>{
      'ms_page': 50,
      'ms_night': night,
    });
    await SharedPreferences.getInstance();

    // A recitation on the bar, so the mini player is part of the screen exactly
    // as it is when he is listening.
    audio.track = const Track('https://example.test/a.mp3', 'آل عمران', 'ياسر الدوسري · مرتل');
    mushafImmersive.value = false;

    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    // The app's own theme, the one on his phone: the page must still turn
    // cream in the day and black at night, whatever the app is wearing.
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        home: Scaffold(
          backgroundColor: night ? Colors.black : pal.bg,
          // Exactly the shell the app uses: the bars below the body, taking
          // their own room, with nothing laid over the page.
          extendBody: false,
          body: Material(
            color: Colors.transparent,
            child: const SafeArea(bottom: false, child: MushafTab()),
          ),
          // The shell's own rule: reading mode takes the bars off the screen and
          // hands their room back to the page.
          bottomNavigationBar: ValueListenableBuilder<bool>(
            valueListenable: mushafImmersive,
            builder: (_, hidden, __) {
              if (hidden) return const SizedBox.shrink();
              final pagePal = night ? nightPaperPal(pal) : paperPal(pal);
              return ColoredBox(
                color: night ? kNightPaper : kPaper,
                child: Theme(
                  data: buildTheme(pagePal),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const MiniPlayer(),
                    AppNavBar(p: pagePal, tab: 1, onTap: (_) {}),
                  ]),
                ),
              );
            },
          ),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 26; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
  }

  /// One plain tap brings the reciter bar back, exactly as it looks when he is
  /// listening and reading at the same time.
  Future<void> showBar(WidgetTester tester) async {
    await tester.tapAt(const Offset(196, 300));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(find.textContaining('القارئ'), findsOneWidget);
  }

  testWidgets('the bars sit under the page, ivory', (tester) async {
    await boot(tester, night: false);
    await settle(tester);
    await showBar(tester);
    await shot(tester, 'mushaf_day');

    // Another tap takes the bars away and the page takes their room back.
    await tester.tapAt(const Offset(196, 300));
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await shot(tester, 'mushaf_fit_hidden');
  });

  testWidgets('the bars sit under the page, night', (tester) async {
    await boot(tester, night: true);
    await settle(tester);
    await showBar(tester);
    await shot(tester, 'mushaf_fit_night');
  });

  /// The page's own day/night switch: one tap turns the page black without
  /// touching the app's theme, and the icon offers the way back.
  testWidgets('the page switch turns day to night and back', (tester) async {
    await boot(tester, night: false);
    await settle(tester);
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);
    expect(mushafNight.value, isFalse);
    final appTheme = Theme.of(tester.element(find.byType(MushafTab)));
    await tester.tap(find.byIcon(Icons.dark_mode_rounded));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    expect(mushafNight.value, isTrue);
    expect(find.byIcon(Icons.light_mode_rounded), findsOneWidget);
    // The app's own theme is the same one it was wearing before the tap.
    final after = Theme.of(tester.element(find.byType(MushafTab)));
    expect(after.extension<Pal>()!.key, appTheme.extension<Pal>()!.key);
    expect(after.scaffoldBackgroundColor, appTheme.scaffoldBackgroundColor);
    await shot(tester, 'mushaf_day_to_night');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
