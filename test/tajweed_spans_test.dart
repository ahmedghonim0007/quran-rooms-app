import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/mushaf_tajweed.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('tajweed spans reach the words', () async {
    await MushafTajweed.load();
    // ignore: avoid_print
    print('ready=${MushafTajweed.ready}');
    const style = TextStyle(fontSize: 20, color: Colors.black);
    for (final w in <List<Object>>[
      ['ٱلرَّحْمَـٰنِ', '1:1', 1],
      ['ٱلْعَـٰلَمِينَ', '1:2', 3],
      ['طسٓمٓ', '26:1', 0],
    ]) {
      final spans = MushafTajweed.spans(
          w[0] as String, w[1] as String, w[2] as int, style);
      final colours = spans
          .map((s) => (s as TextSpan).style?.color?.toARGB32().toRadixString(16))
          .toList();
      // ignore: avoid_print
      print('${w[0]} ${w[1]}#${w[2]} spans=${spans.length} $colours');
    }
  });
}
