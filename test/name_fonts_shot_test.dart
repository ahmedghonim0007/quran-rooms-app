import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/theme.dart';

const _fonts = <String, String>{
      'Cairo': 'assets/fonts/Cairo-var.ttf',
  'ArefRuqaa': '/tmp/fonts/ArefRuqaa-Regular.ttf.ttf',
  'Amiri': '/tmp/fonts/Amiri-Regular.ttf.ttf',
  'Gulzar': '/tmp/fonts/Gulzar-Regular.ttf',
  'Katibeh': '/tmp/fonts/Katibeh-Regular.ttf',
  'Mirza': '/tmp/fonts/Mirza-Regular.ttf',
  'ReemKufi': '/tmp/fonts/ReemKufi.ttf',
};

Future<void> _load(String family, String path) async {
  final f = File(path);
  if (!f.existsSync()) {
    debugPrint('MISSING $path');
    return;
  }
  await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
}

Widget _gold(Widget child) => ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFF3D18A), Color(0xFFE3B65E), Color(0xFFC08F32)],
        stops: [0.0, 0.55, 1.0],
      ).createShader(r),
      blendMode: BlendMode.srcATop,
      child: child,
    );

Widget _word(String family, double size, {double height = 1.4}) => _gold(Padding(
      // nastaliq glyphs overshoot the text box; pad so the gold shader covers the ink
      padding: EdgeInsets.symmetric(vertical: size * .55, horizontal: size * .25),
      child: Text(
        'سكون',
        textDirection: TextDirection.rtl,
        style: TextStyle(
            fontFamily: family, fontSize: size, height: height, color: Colors.white, decoration: TextDecoration.none),
      ),
    ));

void main() {
  testWidgets('name fonts', (tester) async {
    for (final e in _fonts.entries) {
      await _load(e.key, e.value);
    }
    await _load('LatinLabel', '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
    tester.view.physicalSize = const Size(1800, 1100);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');

    for (final e in _fonts.entries) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal),
          home: ColoredBox(
            color: pal.bg,
            child: Column(children: [
              // exactly the size it carries in the home header today (17 px)
              Container(
                height: 120,
                width: double.infinity,
                color: pal.bg,
                padding: const EdgeInsets.only(right: 24, top: 40),
                child: Align(alignment: Alignment.topRight, child: _word(e.key, 17, height: 1.2)),
              ),
              Container(height: 1, color: pal.text.withValues(alpha: .07)),
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(padding: const EdgeInsets.all(40), child: _word(e.key, 190)),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(30, 0, 30, 22),
                child: Row(children: [
                  Text(e.key,
                      style: TextStyle(
                          fontFamily: 'LatinLabel',
                          fontSize: 15,
                          color: pal.text.withValues(alpha: .45),
                          letterSpacing: .6)),
                  const Spacer(),
                  Text('17 px  ·  190 px',
                      style: TextStyle(
                          fontFamily: 'LatinLabel', fontSize: 13, color: pal.text.withValues(alpha: .28))),
                ]),
              ),
            ]),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 1);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/font_${e.key}.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  });
}
