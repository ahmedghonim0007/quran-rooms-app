import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhan_plan.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/prayer.dart';

/// What the phone is asked to arm: the coming days' reminders and adhans, with
/// their words already written, so the alarm fires with nothing to look up.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('quranrooms/adhan');
  late List<Map<Object?, Object?>> sent;
  late List<Map<Object?, Object?>> times;

  setUp(() {
    sent = <Map<Object?, Object?>>[];
    times = <Map<Object?, Object?>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'sync') {
        final args = call.arguments as Map<Object?, Object?>;
        final alarms = args['alarms'] as List<Object?>;
        sent = alarms.map((e) => e as Map<Object?, Object?>).toList();
        times = ((args['times'] as List<Object?>?) ?? <Object?>[]).map((e) => e as Map<Object?, Object?>).toList();
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });

  test('every set prayer gets its reminder and its adhan for the coming days', () async {
    i18n.gLang = 'ar';
    AdhanAudio.rootOverride = Directory.systemTemp.createTempSync('adhan').path;
    final place = PrayerPlace(label: 'القاهرة، مصر', lat: 30.0626, lon: 31.2497, tzName: 'Africa/Cairo', auto: false, country: 'EG');
    final plan = AdhanPlan();
    plan.by[4] = AdhanChoice(on: true, mu: 15, ti: 0, lead: 10); // المغرب: محمد رفعت
    plan.by[0] = AdhanChoice(on: true, mu: 0, ti: 0, lead: 0); // الفجر
    plan.by[1] = AdhanChoice(on: true, mu: 0, ti: 0, lead: 15); // الشروق: a message only

    final now = DateTime(2026, 12, 9, 12, 0);
    final count = await AdhanAlarms.sync(
      place: place,
      method: PMethod.egyptian,
      hanafi: false,
      plan: plan,
      now: now,
    );

    expect(count, sent.length);
    expect(count, greaterThan(0));

    // Nothing already past is armed.
    for (final a in sent) {
      expect((a['at']! as int) > now.millisecondsSinceEpoch, isTrue);
    }

    // المغرب: ten minutes before, then the adhan itself.
    final maghribPre = sent.where((a) => a['kind'] == 0 && (a['title']! as String).contains('المغرب')).toList();
    expect(maghribPre, isNotEmpty);
    expect(maghribPre.first['title'], 'فاضل ١٠ دقائق على المغرب');
    final day = computeDay(place, DateTime(2026, 12, 9), PMethod.egyptian);
    expect(maghribPre.first['body'], 'المغرب · ${adhanClock(day.maghrib)}');
    final maghribAdhan = sent.where((a) => a['kind'] == 1 && (a['title']! as String).contains('المغرب')).toList();
    expect(maghribAdhan, isNotEmpty);
    expect(maghribAdhan.first['title'], 'الأذان الآن · المغرب');
    expect(maghribAdhan.first['body'], 'محمد رفعت · ${adhanClock(day.maghrib)}');

    // الفجر has no reminder, only the adhan.
    final fajr = sent.where((a) => (a['title']! as String) == 'الأذان الآن · الفجر').toList();
    expect(fajr, isNotEmpty);
    expect(fajr.every((a) => a['kind'] == 1), isTrue);

    // Sunrise is a plain message: no voice, and no warning before it either.
    final sunrise = sent.where((a) => (a['body']! as String).startsWith('الشروق')).toList();
    expect(sunrise, isNotEmpty);
    expect(sunrise.every((a) => a['kind'] == 0), isTrue);
    expect(sunrise.every((a) => (a['path'] == null)), isTrue);
    expect(sunrise.first['title'], 'انتهى وقت الفجر');
    expect(sent.where((a) => (a['title']! as String).contains('الشروق')), isEmpty);

    // Day and night are marked on each one, so the notification can follow.
    expect(sent.any((a) => a['day'] == true), isTrue);
    expect(sent.any((a) => a['day'] == false), isTrue);
  });

  test('every adhan carries the address of its recording, so a copy that never arrived still has a voice', () async {
    i18n.gLang = 'ar';
    AdhanAudio.rootOverride = Directory.systemTemp.createTempSync('adhan').path;
    final place = PrayerPlace(label: 'القاهرة، مصر', lat: 30.0626, lon: 31.2497, tzName: 'Africa/Cairo', auto: false, country: 'EG');
    final plan = AdhanPlan();
    plan.by[4] = AdhanChoice(on: true, mu: 16, ti: 0, lead: 10);
    await AdhanAlarms.sync(
      place: place,
      method: PMethod.egyptian,
      hanafi: false,
      plan: plan,
      now: DateTime(2026, 12, 9, 12, 0),
    );
    final adhan = sent.where((a) => a['kind'] == 1).toList();
    expect(adhan, isNotEmpty);
    final track = plan.by[4]!.track;
    for (final a in adhan) {
      expect(a['url'], track.url, reason: 'the adhan can fall back to the catalogue');
      expect(a['path'], isNull, reason: 'nothing is on the phone yet in this test');
    }
    // A reminder is a message, not a voice: it carries no address to play.
    for (final a in sent.where((a) => a['kind'] == 0)) {
      expect(a['url'], isNull);
    }
  });

  test('the next-prayer line is sent for every prayer even when no adhan is set', () async {
    i18n.gLang = 'ar';
    AdhanAudio.rootOverride = Directory.systemTemp.createTempSync('adhan').path;
    final place = PrayerPlace(label: 'القاهرة، مصر', lat: 30.0626, lon: 31.2497, tzName: 'Africa/Cairo', auto: false, country: 'EG');
    final now = DateTime(2026, 12, 9, 12, 0);
    await AdhanAlarms.sync(place: place, method: PMethod.egyptian, hanafi: false, plan: AdhanPlan(), now: now);
    expect(sent, isEmpty, reason: 'nothing is set, so no alarms');
    expect(times, isNotEmpty);
    final marks = times.where((e) => e['kind'] == 2).toList();
    final prayers = times.where((e) => e['kind'] != 2).toList();
    expect(prayers.length, greaterThan(5 * (kAdhanDays - 1)));
    // a day mark at sunrise and a night mark at maghrib, every day
    expect(marks.length, greaterThan(2 * (kAdhanDays - 1)));
    expect(marks.where((e) => e['day'] == true).length, greaterThan(kAdhanDays - 2));
    expect(marks.where((e) => e['day'] == false).length, greaterThan(kAdhanDays - 2));
    final first = prayers.first;
    expect(first['title'], startsWith('الصلاة القادمة · '));
    expect((first['at']! as int) > now.millisecondsSinceEpoch, isTrue);
    // sunrise never appears as a prayer
    expect(prayers.any((e) => (e['title']! as String).contains('الشروق')), isFalse);
    // in time order, five a day
    final ats = prayers.map((e) => e['at']! as int).toList();
    expect(ats, orderedEquals([...ats]..sort()));
  });
}
