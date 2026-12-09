import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_rooms/adhan_plan.dart';
import 'package:quran_rooms/data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a plan saved before طوبار was dropped still names the same muezzin', () {
    // The old list had the 1968 طوبار row at index 1 and محمد رفعت at 16.
    final old = <String, dynamic>{
      '4': <String, dynamic>{'on': true, 'mu': 16, 'ti': 0, 'lead': 10},
      '0': <String, dynamic>{'on': true, 'mu': 2, 'ti': 0, 'lead': 0},
    };
    final a = AdhanChoice.fromJson(Map<String, dynamic>.from(old['4'] as Map), migrate: true);
    expect(a.mu, 15);
    expect(a.track.sub, 'محمد رفعت');
    final b = AdhanChoice.fromJson(Map<String, dynamic>.from(old['0'] as Map), migrate: true);
    expect(b.mu, 1, reason: 'a row before the removed one does not move');
  });

  test('a plan saved after the change keeps its indices as they are', () {
    final c = AdhanChoice.fromJson(<String, dynamic>{'on': true, 'mu': 16, 'ti': 0, 'lead': 0});
    expect(c.track.sub, 'محمود خليل الحصري');
  });

  test('the recording address wins over the index', () {
    final url = kMuezzinin[15].tracks[0].url;
    final c = AdhanChoice.fromJson(<String, dynamic>{'on': true, 'mu': 0, 'ti': 0, 'lead': 0, 'u': url});
    expect(c.mu, 15);
    expect(c.track.url, url);
  });

  test('a selection whose recording is gone falls back to the first row', () {
    final gone = 'https://example.invalid/removed.mp3';
    final c = AdhanChoice.fromJson(<String, dynamic>{'on': true, 'mu': 3, 'ti': 0, 'lead': 5, 'u': gone});
    expect(c.mu, 0);
    expect(c.ti, 0);
    expect(c.lead, 5);
    expect(c.track, isNotNull);
  });

  test('a saved plan round-trips its address through the real store', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final p = AdhanPlan();
    p.by[2] = AdhanChoice(on: true, lead: 5)..pick(16, 0);
    await p.save();

    final back = await AdhanPlan.load();
    expect(back.by[2]!.mu, 16);
    expect(back.by[2]!.track.url, kMuezzinin[16].tracks[0].url);
  });

  test('load() migrates a plan written by the older catalogue', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      AdhanPlan.key: jsonEncode(<String, dynamic>{
        '4': <String, dynamic>{'on': true, 'mu': 16, 'ti': 0, 'lead': 10},
      }),
    });
    final back = await AdhanPlan.load();
    expect(back.by[4]!.track.sub, 'محمد رفعت');
  });
}
