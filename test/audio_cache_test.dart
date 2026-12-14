import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/audio_cache.dart';

/// The cache is what makes a second tap on a muezzin or a munshed start at
/// once: the first tap copies the recording to the phone, every tap after it
/// plays from the phone. These tests hold that promise to what it says.
void main() {
  late HttpServer server;
  late Directory root;
  final body = List<int>.generate(40000, (i) => i % 251);

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      if (req.uri.path == '/ok.mp3') {
        req.response.statusCode = 200;
        req.response.headers.contentLength = body.length;
        req.response.add(body);
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });
  });

  tearDownAll(() async => server.close(force: true));

  setUp(() async {
    root = Directory.systemTemp.createTempSync('audio_cache_test');
    AudioCache.rootOverride = root.path;
    await AudioCache.ready();
  });

  String url(String path) => 'http://${server.address.address}:${server.port}$path';

  test('a recording that was never opened is not on the phone', () {
    expect(AudioCache.local(url('/ok.mp3')), isNull);
  });

  test('one copy, the whole file, and the same address finds it again', () async {
    final u = url('/ok.mp3');
    await AudioCache.prefetch(u);
    final path = AudioCache.local(u);
    expect(path, isNotNull);
    expect(File(path!).lengthSync(), body.length);
    // A second call must not fetch or copy anything again.
    final before = File(path).statSync().modified;
    await AudioCache.prefetch(u);
    expect(File(path).statSync().modified, before);
    expect(AudioCache.has(u), isTrue);
  });

  test('an address that answers nothing leaves no half file', () async {
    final u = url('/missing.mp3');
    await AudioCache.prefetch(u);
    expect(AudioCache.local(u), isNull);
    final parts = root.listSync().where((f) => f.path.endsWith('.part')).toList();
    expect(parts, isEmpty);
  });

  test('the name carries the recording own extension and never the whole url', () {
    final a = AudioCache.nameFor('https://archive.org/download/x/a.mp3');
    final b = AudioCache.nameFor('https://archive.org/download/x/b.mp3');
    expect(a, endsWith('.mp3'));
    expect(a, isNot(contains('archive.org')));
    expect(a, isNot(b));
    expect(AudioCache.nameFor('https://h/x.ogg'), endsWith('.ogg'));
    expect(AudioCache.nameFor('https://h/x'), endsWith('.mp3'));
  });

  test('a list warms only its first few', () async {
    final u = url('/ok.mp3');
    await AudioCache.prefetchList(<String>[u, url('/missing.mp3'), url('/missing2.mp3')], limit: 1);
    // The first one is being copied right now or done; the rest were not asked.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(AudioCache.local(u), isNotNull);
  });
}
