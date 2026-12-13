import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('a real download through the app\'s own code', () async {
    HttpOverrides.global = null; // the test binding fakes every request with a 400
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final dir = Directory('/tmp/dlprobe')..createSync(recursive: true);
    Dl.i.rootOverride = dir.path;
    const url = 'https://archive.org/download/Mustafa_Azan/01-Azan_Royalpalace_1948.mp3';
    await Dl.i.startOne('probe', 0, const [DlItem(url, 'probe')]);
    final job = Dl.i.oneJob('probe', 0);
    print('job after start: ${job == null ? "gone" : "running"}');
    print('error: ${Dl.i.lastError('probe', 0)}');
    final f = File('${dir.path}/probe/000.mp3');
    print('file exists: ${f.existsSync()} size: ${f.existsSync() ? f.lengthSync() : -1}');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
