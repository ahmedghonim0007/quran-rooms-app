import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a downloaded item plays from the device, the rest still stream', () async {
    final dir = await Directory.systemTemp.createTemp('dl_play');
    const title = 'محمد عمران';
    final tracks = [
      Track('https://example.test/a.mp3', 'الأول', 'sub'),
      Track('https://example.test/b.mp3', 'الثاني', 'sub'),
    ];
    final id = 't${title.hashCode}';
    final setDir = Directory('${dir.path}/$id')..createSync(recursive: true);
    final file = File('${setDir.path}/000.mp3')..writeAsBytesSync(List<int>.filled(4096, 7));

    SharedPreferences.setMockInitialValues({
      'dl_sets': jsonEncode({
        id: {
          's': [0],
          'b': 4096,
          'n': 2
        }
      })
    });
    app.prefs = await SharedPreferences.getInstance();
    Dl.i.rootOverride = dir.path;
    await Dl.i.prime();

    expect(Dl.i.has(id, 0), isTrue, reason: 'the first item is on the device');
    expect(Dl.i.has(id, 1), isFalse);
    expect(Dl.i.complete(id), isFalse, reason: 'one of two files is not a whole set');

    final q = app.tracksForList(id, tracks);
    expect(q[0].url, file.path, reason: 'the downloaded item must play from the file');
    expect(q[1].url, isNot(contains(setDir.path)), reason: 'the missing item must still stream');
    expect(q[0].title, 'الأول');
    expect(q[1].sub, 'sub');

    // A searched subset still finds each item's own file, by its place in the set.
    final subset = app.tracksForList(id, tracks, only: [tracks[0]]);
    expect(subset.single.url, file.path);
  });
}
