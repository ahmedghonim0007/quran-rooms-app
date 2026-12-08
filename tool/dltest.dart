import 'dart:io';
import 'package:http/http.dart' as http;

Future<void> main() async {
  final base = 'https://cdn.mp3quran.net/audio/ibrahim-akhdar/r1/';
  final client = http.Client();
  for (final n in ['001', '002']) {
    final url = '$base$n.mp3';
    final sw = Stopwatch()..start();
    try {
      final req = http.Request('GET', Uri.parse(url));
      final res = await client.send(req).timeout(const Duration(seconds: 30));
      print('$n status=${res.statusCode} len=${res.contentLength}');
      final f = File('/tmp/dl_$n.mp3');
      final sink = f.openWrite();
      var got = 0;
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
      }
      await sink.flush();
      await sink.close();
      print('$n wrote $got bytes in ${sw.elapsedMilliseconds}ms exists=${f.existsSync()}');
    } catch (e) {
      print('$n FAILED after ${sw.elapsedMilliseconds}ms: $e');
    }
  }
  client.close();
}
