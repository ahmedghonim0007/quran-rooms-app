import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Draws one page of the Madani print from the app's own line data, so a real
/// Quran page can stand in for a picture. Same words, same line breaks, same
/// Uthmani face as the reader.
void main() {
  testWidgets('madani page', (tester) async {
    final font = File('assets/fonts/KFGQPCHafs.otf').readAsBytesSync();
    await (FontLoader('KFGQPCHafs')..addFont(Future.value(ByteData.sublistView(font)))).load();

    final raw = File('assets/quran/lines.json').readAsStringSync();
    final all = jsonDecode(raw) as Map<String, dynamic>;
    final page = all['3'] as Map<String, dynamic>;
    final lines = <String>[];
    for (var i = 1; i <= 15; i++) {
      final words = (page['$i'] as List?) ?? const [];
      lines.add(words.map((w) => (w as List)[1].toString()).join(' '));
    }

    const w = 900.0;
    const h = 1350.0;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec, Rect.fromLTWH(0, 0, w, h));
    // The sheet.
    canvas.drawRect(const Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFF6EFDD));
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = ui.Gradient.radial(const Offset(w / 2, h / 2), w * .85, [
          const Color(0x00000000),
          const Color(0x2A6B4A16),
        ]),
    );
    // A thin rule around the text block, like the print's frame.
    const pad = 46.0;
    canvas.drawRect(
      Rect.fromLTWH(pad, pad, w - pad * 2, h - pad * 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFFC9A227),
    );

    const textW = w - pad * 2 - 26;
    // One size for the whole page: the largest that fits the longest line.
    var size = 40.0;
    for (final l in lines) {
      final tp = TextPainter(
        text: TextSpan(text: l, style: TextStyle(fontFamily: 'KFGQPCHafs', fontSize: 100, color: Colors.black)),
        textDirection: TextDirection.rtl,
      )..layout();
      final need = 100 * textW / tp.width;
      if (need < size) size = need;
    }
    final top = pad + 24;
    final lineH = (h - top * 2) / 15;
    for (var i = 0; i < lines.length; i++) {
      final tp = TextPainter(
        text: TextSpan(
          text: lines[i],
          style: TextStyle(fontFamily: 'KFGQPCHafs', fontSize: size, color: const Color(0xFF1A1206), height: 1),
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(maxWidth: textW);
      tp.paint(canvas, Offset(pad + 13 + (textW - tp.width) / 2, top + i * lineH + (lineH - tp.height) / 2));
    }

    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/quran_page.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}
