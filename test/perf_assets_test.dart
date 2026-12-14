import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// What each bundled data file costs to get from the asset bundle into a
/// usable object, phase by phase. This is the local half of a section's
/// opening time; the network half is measured separately.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const assets = <String>[
    'assets/hadith/bukhari.json.gz',
    'assets/hadith/muslim.json.gz',
    'assets/hadith/abudawud.json.gz',
    'assets/hadith/riyadsalihin.json.gz',
    'assets/quran/uthmani.txt',
    'assets/qiraat/manifest.json',
    'assets/adhkar/hisn.json',
    'assets/adhkar/adhkar.json',
    'assets/cities.json',
  ];

  test('cost of each bundled data file', () async {
    for (final a in assets) {
      final sw = Stopwatch()..start();
      final data = await rootBundle.load(a);
      final tLoad = sw.elapsedMicroseconds / 1000.0;
      sw.reset();
      final raw = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      List<int> bytes = raw;
      if (a.endsWith('.gz')) bytes = gzip.decode(raw);
      final tUnzip = sw.elapsedMicroseconds / 1000.0;
      sw.reset();
      if (a.endsWith('.json') || a.endsWith('.gz')) {
        jsonDecode(utf8.decode(bytes));
      } else {
        utf8.decode(bytes);
      }
      final tParse = sw.elapsedMicroseconds / 1000.0;
      // ignore: avoid_print
      print('PERF\t$a\t${data.lengthInBytes}\tload=${tLoad.toStringAsFixed(1)}ms'
          '\tunzip=${tUnzip.toStringAsFixed(1)}ms\tparse=${tParse.toStringAsFixed(1)}ms');
    }
  });
}
