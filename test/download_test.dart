import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A real download, not a UI state: three files fetched from the live server
/// through the same code the app runs, then checked on disk.
void main() {
  test('three real surahs land on disk and the set counts as complete', () async {
    SharedPreferences.setMockInitialValues({});
    final dir = Directory.systemTemp.createTempSync('dl_test');
    Dl.i.rootOverride = dir.path;
    const id = 'm1';
    final items = <DlItem>[
      const DlItem('https://cdn.mp3quran.net/audio/ibrahim-akhdar/r1/001.mp3', 'الفاتحة'),
      const DlItem('https://cdn.mp3quran.net/audio/ibrahim-akhdar/r1/112.mp3', 'الإخلاص'),
      const DlItem('https://cdn.mp3quran.net/audio/ibrahim-akhdar/r1/113.mp3', 'الفلق'),
    ];
    expect(Dl.i.complete(id), isFalse);
    await Dl.i.start(id, items);
    expect(Dl.i.complete(id), isTrue, reason: 'every file of the set is on disk');
    for (var i = 0; i < items.length; i++) {
      final path = Dl.i.localPath(id, i);
      expect(path, isNotNull);
      final f = File(path!);
      expect(f.existsSync(), isTrue);
      expect(f.lengthSync(), greaterThan(20000), reason: 'real audio, not an error page');
      final head = f.openSync().readSync(3);
      final mp3 = (head[0] == 0x49 && head[1] == 0x44 && head[2] == 0x33) ||
          (head[0] == 0xFF && (head[1] & 0xE0) == 0xE0);
      expect(mp3, isTrue, reason: 'file $i starts with an MP3 frame or ID3 tag');
      // ignore: avoid_print
      print('FILE $path ${f.lengthSync()}');
    }
    // ignore: avoid_print
    print('TOTAL ${Dl.i.bytes(id)}');
    expect(Dl.i.bytes(id), greaterThan(100000));
  }, timeout: const Timeout(Duration(minutes: 4)));
}
