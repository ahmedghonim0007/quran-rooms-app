import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every page that offers a download, downloaded for real through the app's own
/// code: the surah list (القرآن الصوتي), the haram nights (التراويح/التهجد) and
/// the ibtihal list. The adhan is inside the app, so it has no download at all.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final cases = <String, List<DlItem>>{
    'quran': [const DlItem('https://server8.mp3quran.net/afs/001.mp3', 'الفاتحة')],
    'haram': [const DlItem('https://download.quranicaudio.com/quran/makkah_1440/021.mp3', 'الأنبياء')],
    'ibtihal': [
      const DlItem(
          'https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D8%A2%D8%AE%D8%B0%20%D8%A8%D8%A7%D9%84%D8%B1%D9%88%D8%AD%20%D9%85%D9%86%D9%89%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3',
          'آخذ بالروح منى'),
    ],
  };

  for (final e in cases.entries) {
    test('${e.key} downloads for real', () async {
      HttpOverrides.global = null;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final dir = Directory('/tmp/dl_${e.key}');
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      dir.createSync(recursive: true);
      Dl.i.rootOverride = dir.path;
      unawaited(Dl.i.startOne(e.key, 0, e.value).catchError((Object err, StackTrace st) { debugPrint('[${e.key}] THREW $err'); }));
      String? last;
      for (var i = 0; i < 40; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
        final j = Dl.i.oneJob(e.key, 0);
        if (j == null) break;
        final pct = (j.frac * 100).round();
        if ('$pct' != last) {
          debugPrint('[${e.key}] $pct%  ${j.received} / ${j.expected ?? '?'} bytes');
          last = '$pct';
        }
      }
      final path = Dl.i.localPath(e.key, 0);
      final f = File(path ?? '${dir.path}/${e.key}/000.mp3');
      final err = Dl.i.lastError(e.key, 0);
      debugPrint('[${e.key}] done file=${f.existsSync()} size=${f.existsSync() ? f.lengthSync() : -1} err=$err');
      expect(err, isNull, reason: '${e.key} failed');
      expect(f.existsSync(), isTrue, reason: '${e.key} left no file');
      expect(f.lengthSync(), greaterThan(4096));
    }, timeout: const Timeout(Duration(seconds: 120)));
  }
}
