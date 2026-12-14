import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/audio_cache.dart';

/// What a tap actually costs, measured instead of guessed: how long each host
/// takes to answer, what our own relay takes, and what the same recording costs
/// once it is on the phone. Run with:
///   flutter test test/perf_audio_test.dart -r expanded
void main() {
  const sample = <String, String>{
    'أذان النقشبندي (GitHub)': 'https://github.com/ahmedghonim0007/quran-rooms-app/releases/download/audio-ibtihal/adhan-naqshabandi-clean.mp3',
    'أذان مصطفى إسماعيل (archive.org)': 'https://archive.org/download/Mustafa_Azan/01-Azan_Royalpalace_1948.mp3',
    'ابتهال طه الفشني (archive.org)': 'https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D8%A5%D9%84%D9%87%D9%8A%20%D8%A3%D9%86%D8%AA%20%D9%85%D9%88%D9%84%D8%A7%D9%86%D8%A7%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3',
  };

  test('what a tap costs, cold and warm', () async {
    final root = Directory.systemTemp.createTempSync('audio_perf');
    AudioCache.rootOverride = root.path;
    await AudioCache.ready();
    final rows = <String>[];
    for (final e in sample.entries) {
      final u = e.value;
      final relay = 'https://quran-rooms-signal.ahmedghonim0007.workers.dev/audio?u=${Uri.encodeComponent(u)}';
      final direct = await _firstByte(u);
      final viaRelay = await _firstByte(relay);
      final sw = Stopwatch()..start();
      await AudioCache.prefetch(u);
      final cold = sw.elapsedMilliseconds;
      final local = AudioCache.local(u);
      final size = local == null ? 0 : File(local).lengthSync();
      final w = Stopwatch()..start();
      for (var i = 0; i < 100; i++) {
        AudioCache.local(u);
      }
      final warm = w.elapsedMicroseconds / 100 / 1000;
      rows.add('${e.key}: host ${direct}ms · relay ${viaRelay}ms · first copy ${cold}ms '
          '(${(size / 1048576).toStringAsFixed(1)} MB) · from the phone ${warm.toStringAsFixed(1)}ms');
    }
    // ignore: avoid_print
    print('\n--- audio, measured ---\n${rows.join('\n')}\n-----------------------\n');
    expect(rows, hasLength(sample.length));
  }, timeout: const Timeout(Duration(seconds: 300)));
}

/// Milliseconds until the host starts sending bytes, or -1 when it never did.
Future<int> _firstByte(String url) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  final sw = Stopwatch()..start();
  try {
    final req = await client.getUrl(Uri.parse(url));
    req.headers.set(HttpHeaders.rangeHeader, 'bytes=0-65535');
    final res = await req.close();
    await res.first;
    return sw.elapsedMilliseconds;
  } catch (_) {
    return -1;
  } finally {
    client.close(force: true);
  }
}
