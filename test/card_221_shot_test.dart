import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/update_card.dart';

/// An already-decoded picture, so a render shows it on the next pump.
class _Ready extends ImageProvider<_Ready> {
  _Ready(this.img);
  final ui.Image img;

  @override
  Future<_Ready> obtainKey(ImageConfiguration configuration) => SynchronousFuture<_Ready>(this);

  @override
  ImageStreamCompleter loadImage(_Ready key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: img)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('card 221', (tester) async {
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 21, 30));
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
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final ver = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'))
        .split('+')
        .first
        .split(':')
        .last
        .trim();
    final notes = File('release_notes.txt')
        .readAsLinesSync()
        .where((l) => l.trim().isNotEmpty)
        .toList();
    // Decode the icon up front: a FileImage decode never finishes inside a
    // plain pump, and the card would render its box empty.
    final iconFile = File('assets/app_icon.png');
    if (iconFile.existsSync()) {
      final ready = await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(iconFile.readAsBytesSync());
        final frame = await codec.getNextFrame();
        return _Ready(frame.image);
      });
      appIconHook = () => ready;
    }
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: UpdateGate(
          card: UpdateCard(version: ver, totalBytes: 9322648, notes: notes, onUpdate: () {}),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/card_222.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
