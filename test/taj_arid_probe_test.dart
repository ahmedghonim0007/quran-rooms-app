import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tajweed.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('arid', () async {
    await QuranText.load();
    final q = QuranText.instance!;
    final j = jsonDecode(File('/tmp/taj4.json').readAsStringSync());
    String? markup;
    for (final v in (j['verses'] as List).whereType<Map<String, dynamic>>()) {
      if (v['verse_key'] == '4:176') markup = v['text_uthmani_tajweed'] as String;
    }
    final own = q.ayah(4, 176);
    final runs = alignTajweed(markup!, own);
    final buf = StringBuffer();
    for (final r in runs) {
      buf.write(r.rule == null ? r.text : '${r.text}[${r.rule!.key}]');
    }
    // ignore: avoid_print
    print('TAIL ${buf.toString().substring(buf.length - 90)}');
    // ignore: avoid_print
    print('OWNTAIL ${own.substring(own.length - 30).codeUnits.map((c) => c.toRadixString(16)).join(" ")}');
  });
}
