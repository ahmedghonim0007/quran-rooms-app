import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tajweed.dart';
import 'package:flutter/services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the annotation lands on our own text', () async {
    await QuranText.load();
    final q = QuranText.instance!;
    final j = jsonDecode(File('/tmp/taj5.json').readAsStringSync());
    var coloured = 0;
    var total = 0;
    final per = <String, int>{};
    for (final v in (j['verses'] as List).whereType<Map<String, dynamic>>()) {
      final key = v['verse_key'] as String;
      final parts = key.split(':');
      final own = q.ayah(int.parse(parts[0]), int.parse(parts[1]))
          .replaceAll(RegExp('[\u06DF\u06E2]'), '');
      if (own.isEmpty) continue;
      final runs = alignTajweed(v['text_uthmani_tajweed'] as String, own);
      final joined = runs.map((r) => r.text).join();
      expect(joined, own);
      total += own.replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED]'), '').length;
      for (final r in runs) {
        if (r.rule != null) {
          final letters = r.text
              .replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
              .length;
          coloured += letters;
          per[r.rule!.key] = (per[r.rule!.key] ?? 0) + letters;
        }
      }
    }
    // ignore: avoid_print
    print('coloured $coloured of $total base letters  $per');
  });
}
