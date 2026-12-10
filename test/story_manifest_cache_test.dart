import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_rooms/stories.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The episode list must not fall back to the copy the build carried while a
/// newer one is sitting on the phone, and it must keep trying when the network
/// is down instead of settling for a short list.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late String bundledRaw;

  setUpAll(() async {
    bundledRaw = await rootBundle.loadString(StoryFeed.bundled);
  });

  /// The bundled manifest with one more episode on the end, the way a phone
  /// that fetched after a new episode shipped would hold it.
  String withExtra() {
    final m = jsonDecode(bundledRaw) as Map<String, dynamic>;
    final eps = (m['episodes'] as List<dynamic>).toList();
    final last = Map<String, dynamic>.from(eps.last as Map);
    last['id'] = 'seerah-99';
    last['number'] = 999;
    last['title'] = 'حلقة من الشبكة';
    last['audio'] = 'seerah-99.mp3';
    eps.add(last);
    m['episodes'] = eps;
    return jsonEncode(m);
  }

  test('a saved manifest is shown when the network is down', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      StoryFeed.cacheKey: withExtra(),
    });
    StoryFeed.resetForTest();
    StoryFeed.retryWaits = const <Duration>[];
    StoryFeed.fetch = (Uri u) async => throw Exception('offline');

    await StoryFeed.load();

    final titles = StoryFeed.episodes.value.map((e) => e.title).toList();
    expect(titles.contains('حلقة من الشبكة'), isTrue,
        reason: 'the saved list, not the bundled one, must be drawn');
    expect(StoryFeed.stale.value, isTrue,
        reason: 'nothing was confirmed against the repo on this run');
  });

  test('a fetched manifest replaces the list and is saved for next time',
      () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    StoryFeed.resetForTest();
    StoryFeed.retryWaits = const <Duration>[];
    final raw = withExtra();
    StoryFeed.fetch = (Uri u) async => http.Response(raw, 200,
        headers: <String, String>{'content-type': 'application/json'});

    await StoryFeed.load();

    expect(StoryFeed.stale.value, isFalse);
    expect(StoryFeed.episodes.value.map((e) => e.title).contains('حلقة من الشبكة'),
        isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getString(StoryFeed.cacheKey), isNotNull,
        reason: 'the manifest that landed must be kept on the phone');
    expect(p.getInt(StoryFeed.cacheAtKey), isNotNull);
  });

  test('the list is the bundled copy while nothing else exists', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    StoryFeed.resetForTest();
    StoryFeed.retryWaits = const <Duration>[];
    StoryFeed.fetch = (Uri u) async => throw Exception('offline');

    await StoryFeed.load();

    final bundled = StoryFeed.parse(bundledRaw);
    expect(StoryFeed.episodes.value.length, bundled.length);
    expect(StoryFeed.stale.value, isTrue);
  });
}
