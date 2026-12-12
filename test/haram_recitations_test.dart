import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/haram_recitations.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/theme.dart';

/// Ayah counts read straight from the bundled Uthmani text, so the list in
/// code cannot drift from the text the app already ships.
List<int> _countsFromText() {
  final counts = List<int>.filled(114, 0);
  for (final line in File('assets/quran/uthmani.txt').readAsLinesSync()) {
    final parts = line.split('|');
    if (parts.length < 3) continue;
    final surah = int.tryParse(parts[0]);
    final ayah = int.tryParse(parts[1]);
    if (surah == null || ayah == null) continue;
    if (ayah > counts[surah - 1]) counts[surah - 1] = ayah;
  }
  return counts;
}

void main() {
  test('every reciter has whole surahs, a portrait, and no duplicate surah', () {
    final ids = <String>{};
    final names = <String>{};
    for (final reader in haramReciters) {
      // A reader can carry only the nights he led, with no whole-surah album.
      if (reader.recordings.isEmpty) {
        expect(reader.nights, isNotEmpty);
      } else {
        expect(reader.recordings.length, greaterThanOrEqualTo(5));
      }
      expect(ids.add(reader.id), isTrue);
      expect(names.add(reader.name), isTrue);
      if (reader.portrait != null) {
        expect(File('assets/haram/${reader.id}.jpg').existsSync(), isTrue);
      } else {
        expect(reader.photoSource, isNull);
      }
      final keys = reader.recordings.map((r) => '${r.year}/${r.surah}').toList();
      expect(keys.toSet().length, keys.length);
    }
    expect(haramReciters.length, greaterThanOrEqualTo(6));
  });

  test('clips are gone: every entry is the untouched original file', () {
    for (final reader in haramReciters) {
      for (final recording in reader.recordings) {
        final uri = Uri.parse(recording.url);
        expect(uri.scheme, 'https');
        expect(uri.host, 'download.quranicaudio.com');
        expect(
          uri.path,
          contains(
            reader.venue == 'الحرم المكي'
                ? '/makkah_${recording.year}/'
                : '/madinah_${recording.year}/',
          ),
        );
        expect(uri.path.endsWith('.mp3'), isTrue);
        expect(recording.albumUrl, startsWith('https://quranicaudio.com/quran/'));
      }
    }
    final tracks = [
      for (final reader in haramReciters)
        for (final r in reader.recordings) Track(r.url, r.title, reader.name),
    ];
    expect(tracks.every((t) => t.clipStart == null && t.clipEnd == null), isTrue);
  });

  test('surah ranges match the bundled Uthmani text', () {
    final counts = _countsFromText();
    expect(counts, kAyahCounts);
    for (final reader in haramReciters) {
      for (final r in reader.recordings) {
        expect(r.ayahCount, counts[r.surah - 1]);
        expect(r.ayahs, contains('1–${counts[r.surah - 1]}'));
      }
    }
  });

  test('a reader carries the seasons he actually recited in', () {
    final sudais = haramReciters.firstWhere((r) => r.id == 'sudais');
    expect(sudais.recordings.map((r) => r.year).toSet().length, greaterThanOrEqualTo(4));
    expect(sudais.recordings.map((r) => r.albumUrl).toSet().length, greaterThanOrEqualTo(4));
    final dosari = haramReciters.firstWhere((r) => r.id == 'dosari');
    expect(dosari.recordings.map((r) => r.year).toSet().length, greaterThanOrEqualTo(3));
  });


  test('every taraweeh night is a whole original file over https', () {
    var nights = 0;
    for (final reader in haramReciters) {
      final keys = <String>{};
      for (final n in reader.nights) {
        nights++;
        final uri = Uri.parse(n.url);
        expect(uri.scheme, 'https');
        expect(uri.host, 'archive.org');
        expect(uri.path, contains('/download/'));
        expect(uri.path.endsWith('.mp3'), isTrue);
        expect(n.part, isNotEmpty);
        expect(n.year, greaterThanOrEqualTo(1434));
        expect(n.night, inInclusiveRange(1, 30));
        expect(n.venue, anyOf('M', 'D'));
        expect(keys.add('${n.year}/${n.night}/${n.part}/${n.url}'), isTrue);
      }
    }
    expect(nights, greaterThan(500));
  });

  test('taraweeh and tahajjud are two different lists, never mixed', () {
    var tar = 0;
    var tah = 0;
    for (final reader in haramReciters) {
      for (final n in reader.nights) {
        expect(n.kind, anyOf('taraweeh', 'tahajjud'));
        if (n.kind == 'tahajjud') {
          tah++;
        } else {
          tar++;
        }
      }
    }
    expect(tar, greaterThan(300));
    expect(tah, greaterThan(200));
  });

  testWidgets(
    'a reciter opens only their surahs and tapping plays the whole file',
    (tester) async {
      gLang = 'ar';
      List<Track>? queue;
      int? index;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(kPalettes.first),
          home: HaramRecitationsPage(
            onPlay: (tracks, selected) async {
              queue = tracks;
              index = selected;
            },
          ),
        ),
      );
      await tester.tap(find.text('ياسر الدوسري'));
      await tester.pumpAndSettle();
      expect(find.text('سورة نوح'), findsNothing);
      final rows = find.byType(ListTile);
      expect(rows, findsWidgets);
      await tester.tap(rows.first);
      final dosari = haramReciters.first;
      expect(index, 0);
      expect(queue?.length, dosari.recordings.length);
      expect(queue?.first.url, dosari.recordings.first.url);
      expect(
        queue?.every(
          (t) =>
              t.directOnly &&
              t.mirror == null &&
              t.cdn == null &&
              t.clipStart == null &&
              t.clipEnd == null,
        ),
        isTrue,
      );
    },
  );
}
