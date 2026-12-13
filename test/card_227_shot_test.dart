import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/update_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The card exactly as 1.0.227 will show it, with the notes the release really
/// publishes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('1.0.227 card', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{});
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 14, 0, 25));
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    await tester.runAsync(() async {
      await precacheImage(const AssetImage('assets/app_icon.png'), tester.binding.rootElement!);
    });
    final notes = File('/tmp/notes228.txt').readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();
    tester.view.physicalSize = const Size(786, 1100);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: Builder(builder: (c) {
          final p = c.p;
          return Material(
            color: p.bg,
            child: UpdateGate(
              card: UpdateCard(
                  version: '1.0.228',
                  totalBytes: 8933131,
                  patchBytes: 8933131,
                  notes: notes,
                  onUpdate: () {},
                ),
            ),
          );
        }),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/card_228.png').writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print('CARD: ${notes.length} notes, size text present = ${find.textContaining('ميجا').evaluate().isNotEmpty}');
  });
}
