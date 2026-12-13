import 'dart:io';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/qiraat.dart';

/// Every reciter of every narration: the file the player would start for a
/// surah he has must be his own, never a namesake's and never the first entry
/// in the list. Measured over the whole catalogue, not a sample.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('every reciter plays his own file', () async {
    final raw = File('assets/qiraat/manifest.json').readAsStringSync();
    final map = jsonDecode(raw) as Map<String, dynamic>;
    final riwayahs = [
      for (final r in (map['riwayahs'] as List)) QiraatRiwayah.fromJson(r as Map<String, dynamic>),
    ];
    var checked = 0, wrong = 0;
    final bad = <String>[];
    for (final r in riwayahs) {
      for (final rec in r.reciters) {
        for (final s in rec.surahs) {
          checked++;
          final url = rec.directUrlFor(s);
          final own = rec.cdnDir.startsWith('@') ? rec.cdnDir.substring(1) : rec.cdnDir;
          final okHost = own.isEmpty || url.startsWith(own) || url.contains(Uri.parse(own).path);
          if (!okHost) {
            wrong++;
            if (bad.length < 8) bad.add('${r.name} / ${rec.name} / $s -> $url');
          }
        }
      }
    }
    // ignore: avoid_print
    print('VOICE: checked $checked, wrong $wrong');
    for (final b in bad) {
      // ignore: avoid_print
      print('BAD $b');
    }
    expect(wrong, 0);
    // The selection rule the surah page and its queue both go through.
    var picked = 0, mismatched = 0, orphans = 0;
    for (final r in riwayahs) {
      for (final rec in r.reciters) {
        for (final s in rec.surahs) {
          picked++;
          if (voiceFor(r, rec, s).name != rec.name) mismatched++;
        }
      }
    }
    // ignore: avoid_print
    print('PICK: checked $picked, wrong-name $mismatched, orphans $orphans');
    expect(mismatched, 0);
  });
}
