import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';

/// The adhan recordings ship inside the app: the tap plays from the APK, with
/// no connection and no spinner, on a phone whose data has run out.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the two adhans are bundled with the app', () async {
    for (final e in const {
      'assets/audio/adhan-youssef-maaty.mp3': 5997266,
      'assets/audio/adhan-naqshabandi-2.mp3': 4762626,
    }.entries) {
      final d = await rootBundle.load(e.key);
      expect(d.lengthInBytes, e.value, reason: e.key);
      final head = d.buffer.asUint8List(0, 3);
      // An mp3 starts with an ID3 tag or a frame sync, never with html.
      final isMp3 = (head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33) ||
          (head[0] == 0xFF && (head[1] & 0xE0) == 0xE0);
      expect(isMp3, isTrue, reason: '${e.key} does not start like an mp3');
    }
  });

  test('the catalogue points at the bundled copies, not at a url', () {
    final urls = <String>[
      for (final m in kMuezzinin)
        for (final t in m.tracks) t.url,
    ];
    expect(urls, contains('asset:assets/audio/adhan-youssef-maaty.mp3'));
    expect(urls, contains('asset:assets/audio/adhan-naqshabandi-2.mp3'));
    expect(urls.where((u) => u.contains('adhan-audio-v2')), isEmpty);
  });
}
