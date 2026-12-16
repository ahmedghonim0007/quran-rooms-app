import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tajweed.dart';

bool isMark(int c) =>
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) ||
    c == 0x0670 ||
    (c >= 0x06D6 && c <= 0x06ED);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('what the page paints', () async {
    await QuranText.load();
    final q = QuranText.instance!;
    final markup = <String, String>{};
    for (final f in const ['/tmp/taj4.json', '/tmp/taj5.json', '/tmp/taj6.json']) {
      final j = jsonDecode(File(f).readAsStringSync());
      for (final v in (j['verses'] as List).whereType<Map<String, dynamic>>()) {
        markup[v['verse_key'] as String] = v['text_uthmani_tajweed'] as String;
      }
    }
    var base = 0, tinted = 0, ayahs = 0, missing = 0;
    final per = <String, int>{};
    for (final a in q.page(106)) {
      ayahs++;
      final own = (a.text as String).replaceAll(RegExp('[\u06DF\u06E2]'), '');
      final m = markup['${a.surah}:${a.number}'];
      if (m == null || m.isEmpty) {
        missing++;
        continue;
      }
      for (final r in alignTajweed(m, own)) {
        final letters = r.text.runes.where((c) => !isMark(c)).length;
        base += letters;
        if (r.rule != null) {
          tinted += letters;
          per[r.rule!.key] = (per[r.rule!.key] ?? 0) + letters;
        }
      }
    }
    // ignore: avoid_print
    print('page 106: ayahs=$ayahs missing_markup=$missing base_letters=$base tinted=$tinted');
    // ignore: avoid_print
    print('per rule: $per');
  });
}
