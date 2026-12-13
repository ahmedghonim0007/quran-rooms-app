import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show AppNavBar, MiniPlayer, ProfilePage;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The section tiles and the profile picture, on both grounds.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _frames(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 260)));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

const String _cairoPlaceJson =
    '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

const String _avatarB64 =
    'iVBORw0KGgoAAAANSUhEUgAAAEAAAABACAIAAAAlC+aJAAAA4UlEQVR42tXCg5EgAAAEwY1zIpkU/vBn27ZthHVxbFfnV6rnR6rnW6rnS6rnU6rnQ6rnXarnTarnVarnRarnWarnSarnUarnQarnXqrnTqrnVqrnRqrnWqrnSqrnUqrnQqrnXKrnTKrnVKrnRKrnWKrnSKrnUKrnQKpnX6pnT6pnV6pnR6pnW6pnS6pnU6pnQ6pnXapnTapnVapnRapnWapnSapnUapnQapnXqpnTqpnVqpnRqpnWqpnSapnUapnQapnXKpnTKpnVKpnRKrnv1TPsFTPkFTPoFTPgFTPP6n+B9BQqVphXZCrAAAAAElFTkSuQmCC';

Future<void> _loadFonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Future<void> _boot(WidgetTester tester, {bool photo = false}) async {
  await _loadFonts();
  SharedPreferences.setMockInitialValues(<String, Object>{
    'name': 'أحمد',
    'age': 19,
    'gender': 'male',
    'country': 'مصر',
    'p_ver': 1,
    'prayer_v1': '{"place":$_cairoPlaceJson,"method":0,"hanafi":false}',
    if (photo) 'photo_b64': _avatarB64,
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1179, 2550);
  tester.view.devicePixelRatio = 3;
}

Widget _shell(GlobalKey key, Pal p, Widget body) {
  return RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(p),
      locale: const Locale('ar'),
      home: Scaffold(
        backgroundColor: p.bg,
        extendBody: true,
        body: SafeArea(bottom: false, child: body),
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          const MiniPlayer(),
          AppNavBar(p: p, tab: 0, onTap: (int i) {}),
        ]),
      ),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ),
  );
}

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final ic = File(f);
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final key in const ['calm', 'rose']) {
    testWidgets('home tiles on $key', (tester) async {
      await _boot(tester);
      final pal = kPalettes.firstWhere((p) => p.key == key);
      final k = GlobalKey();
      await tester.pumpWidget(_shell(k, pal, app.HomePage(go: (int i) {})));
      await _frames(tester);
      await _shot(tester, k, '/downloads/tiles_${key}.png');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('home with a chosen picture', (tester) async {
    await _boot(tester, photo: true);
    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    final k = GlobalKey();
    await tester.pumpWidget(_shell(k, pal, app.HomePage(go: (int i) {})));
    await _frames(tester);
    await _shot(tester, k, '/downloads/home_photo_set.png');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  for (final photo in const [false, true]) {
    testWidgets('profile ${photo ? 'with' : 'without'} a picture', (tester) async {
      await _boot(tester, photo: photo);
      final pal = kPalettes.firstWhere((p) => p.key == 'calm');
      final k = GlobalKey();
      await tester.pumpWidget(_shell(k, pal, const ProfilePage()));
      await _frames(tester);
      await _shot(tester, k, '/downloads/profile_${photo ? 'photo' : 'initial'}.png');
    });
  }
}
