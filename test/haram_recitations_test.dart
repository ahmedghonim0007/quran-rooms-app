import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/haram_recitations.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/theme.dart';

void main() {
  test(
    'venue-specific audio sources are HTTPS, unique, and from QuranicAudio',
    () {
      final urls = <String>{};
      for (final reader in haramReciters) {
        expect(reader.recordings, isNotEmpty);
        for (final recording in reader.recordings) {
          final uri = Uri.parse(recording.url);
          expect(uri.scheme, 'https');
          expect(uri.host, 'download.quranicaudio.com');
          expect(
            uri.path,
            contains(
              reader.venue == 'الحرم المكي'
                  ? '/makkah_1447/'
                  : '/madinah_1442/',
            ),
          );
          expect(urls.add(recording.url), isTrue);
        }
      }
    },
  );

  testWidgets(
    'a reciter opens only their recordings and tapping plays in-app',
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
      expect(find.text('سورة الشورى'), findsOneWidget);
      expect(find.text('سورة نوح'), findsNothing);
      await tester.tap(find.text('سورة الواقعة'));
      expect(index, 1);
      expect(queue?.length, 3);
      expect(queue?[1].url, haramReciters.first.recordings[1].url);
      expect(
        queue?.every((t) => t.directOnly && t.mirror == null && t.cdn == null),
        isTrue,
      );
    },
  );
}
