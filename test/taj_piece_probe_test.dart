import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  testWidgets('piece probe', (tester) async {
    final b = File('assets/fonts/KFGQPCHafs.otf').readAsBytesSync();
    await (FontLoader('KFGQPCHafs')
          ..addFont(Future.value(ByteData.sublistView(b))))
        .load();
    const word = 'تَأْمَ۫نَّا';
    final ink = Color(0xFF221C11);
    final gh = Color(0xFFD0245E);
    const st = TextStyle(fontFamily: 'KFGQPCHafs', fontSize: 44, height: 2.0);
    tester.view.physicalSize = const Size(600 * 2, 300 * 2);
    tester.view.devicePixelRatio = 2;
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: ColoredBox(
            color: Colors.white,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(word, style: st.copyWith(color: ink)),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'تَأْمَ۫', style: st.copyWith(color: ink)),
                    TextSpan(text: 'نَّ', style: st.copyWith(color: gh)),
                    TextSpan(text: 'ا', style: st.copyWith(color: ink)),
                  ]),
                  style: st.copyWith(color: ink),
                ),
                Text.rich(
                  TextSpan(children: [
                    TextSpan(text: 'تَأْمَ۫ن', style: st.copyWith(color: ink)),
                    TextSpan(text: 'َّ', style: st.copyWith(color: gh)),
                    TextSpan(text: 'ا', style: st.copyWith(color: ink)),
                  ]),
                  style: st.copyWith(color: ink),
                ),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() async {
      final rb = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await rb.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/taj_piece_probe.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
