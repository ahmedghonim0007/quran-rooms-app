import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A real download, over the real network, into a real folder: the same code
/// the app runs when he taps تنزيل.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a track really lands in the app folder', () async {
    // The test binding fakes every socket; this test wants the real one.
    HttpOverrides.global = null;
    final dir = Directory.systemTemp.createTempSync('dl_real');
    SharedPreferences.setMockInitialValues(<String, Object>{});
    Dl.i.rootOverride = dir.path;
    await Dl.i.prime();

    const url = 'https://server8.mp3quran.net/afs/001.mp3';
    await Dl.i.startOne('probe', 0, const [DlItem(url, 'الفاتحة')]);

    final deadline = DateTime.now().add(const Duration(seconds: 90));
    while (Dl.i.oneJob('probe', 0) != null && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
    final job = Dl.i.oneJob('probe', 0);
    expect(job, isNull, reason: 'the job finished');

    final f = File('${dir.path}/probe/000.mp3');
    expect(f.existsSync(), isTrue, reason: 'the file is on disk');
    expect(f.lengthSync(), greaterThan(4096), reason: 'and it holds audio, not an error page');
    expect(Dl.i.localPath('probe', 0), f.path, reason: 'the player can find it offline');

    // A fresh launch reads the state back from storage, not from memory.
    await Dl.i.reloadFromStorage();
    expect(Dl.i.localPath('probe', 0), f.path, reason: 'the download survives a restart');
    dir.deleteSync(recursive: true);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
