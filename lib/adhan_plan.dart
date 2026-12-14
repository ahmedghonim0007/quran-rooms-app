/// Per-prayer adhan: the muadhin each prayer calls with, how many minutes
/// before it he wants to be warned, and the alarms that make both happen while
/// the app is closed.
///
/// The times are already computed on the device (see prayer.dart), so this file
/// turns them into a list of instants with the words that belong to each, hands
/// that list to the Android side, and keeps a local copy of the chosen
/// recording so a prayer never waits on the network.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'data.dart';
import 'i18n.dart';
import 'prayer.dart';

/// The rows of [kPrayerKeys] that can carry something: the five prayers and
/// sunrise. Sunrise only ever gets a plain notification, never a voice.
const List<int> kAdhanPrayers = <int>[0, 1, 2, 3, 4, 5];

/// Sunrise: the row that tells him the fajr time is over. Nothing plays.
const int kSunrise = 1;

/// How many days ahead the alarms are written. The list is rebuilt whenever the
/// screen opens or the app comes back, so this only has to cover a phone that
/// stays shut for a while.
const int kAdhanDays = 15;

/// Whether the standing next-prayer line stays in the shade. On until he turns
/// it off from the prayer screen's settings.
const String kNextStripKey = 'next_strip_on';

/// What one prayer does at its time: whose adhan, and how long before it the
/// reminder comes. A prayer with neither is left alone.
class AdhanChoice {
  AdhanChoice({this.on = false, this.mu = 0, this.ti = 0, this.lead = 0});

  /// Whether the adhan itself plays at the prayer's time.
  bool on;

  /// Index into [kMuezzinin], and the recording inside that muezzin's list.
  int mu;
  int ti;

  /// The recording this choice actually names. Saved with the indices so a
  /// later change to the catalogue can find it again instead of landing on
  /// whichever muezzin happens to sit at the old index.
  String? url;

  /// Points the choice at one muezzin and one of his recordings.
  void pick(int m, int t) {
    mu = m;
    ti = t;
    url = track.url;
  }

  /// Minutes before the prayer to warn. Zero means no warning.
  int lead;

  Muezzin get muezzin => kMuezzinin[mu];

  Track get track {
    final list = kMuezzinin[mu].tracks;
    return list[ti < 0 || ti >= list.length ? 0 : ti];
  }

  bool get quiet => !on && lead == 0;

  AdhanChoice copy() => AdhanChoice(on: on, mu: mu, ti: ti, lead: lead)..url = url;

  Map<String, dynamic> toJson() => <String, dynamic>{'on': on, 'mu': mu, 'ti': ti, 'lead': lead, 'u': url ?? track.url};

  static AdhanChoice fromJson(Map<String, dynamic> m, {bool migrate = false}) {
    final c = AdhanChoice();
    c.on = m['on'] == true;
    final saved = m['u'] as String?;
    if (saved != null && saved.isNotEmpty) {
      for (var i = 0; i < kMuezzinin.length; i++) {
        final list = kMuezzinin[i].tracks;
        for (var t = 0; t < list.length; t++) {
          if (list[t].url == saved) {
            c.mu = i;
            c.ti = t;
            c.url = saved;
            c.lead = (m['lead'] as num?)?.toInt() ?? 0;
            return c;
          }
        }
      }
      // The recording is gone: fall back to a valid row rather than to a name
      // that no longer means the same thing.
      c.mu = 0;
      c.ti = 0;
      c.url = c.track.url;
      c.lead = ((m['lead'] as num?)?.toInt() ?? 0).clamp(0, 180);
      return c;
    }
    var mu = (m['mu'] as num?)?.toInt() ?? 0;
    if (migrate) {
      // Plans saved before the 1968 طوبار row was removed carry an index into
      // the older, longer list, so everything after that row moved down by one.
      if (mu > _kRemovedTobar) mu -= 1;
      // And everything from محمد جازي onward moved up by one when he returned.
      if (mu >= _kAddedJazi) mu += 1;
    }
    c.mu = mu < 0 || mu >= kMuezzinin.length ? 0 : mu;
    final ti = (m['ti'] as num?)?.toInt() ?? 0;
    c.ti = ti < 0 || ti >= kMuezzinin[c.mu].tracks.length ? 0 : ti;
    c.lead = ((m['lead'] as num?)?.toInt() ?? 0).clamp(0, 180);
    c.url = c.track.url;
    return c;
  }
}

/// The five prayers' choices, saved as one map.
/// Where the removed "أذان الفجر ١٩٦٨" طوبار row used to sit, so a plan saved
/// before it was dropped can still be read.
const int _kRemovedTobar = 1;

/// Where محمد جازي sits in the list now. A plan saved before he came back is
/// read past him as well as past the removed طوبار row.
const int _kAddedJazi = 20;

class AdhanPlan {
  AdhanPlan();

  static const String key = 'adhan_v1';

  /// False once a saved plan has been read, which is how the app tells a reader
  /// who has never chosen anything from one who has chosen and then switched
  /// things off. The default only ever touches the first kind.
  bool fresh = true;

  final Map<int, AdhanChoice> by = <int, AdhanChoice>{
    for (final i in kAdhanPrayers) i: AdhanChoice(),
  };

  /// True when nothing at all is set, which is how the screen knows to stay
  /// quiet about permissions until he asks for something.
  bool get quiet => by.values.every((c) => c.quiet);

  static Future<AdhanPlan> load() async {
    final plan = AdhanPlan();
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) return plan;
      plan.fresh = false;
      final m = jsonDecode(raw) as Map<String, dynamic>;
      for (final e in m.entries) {
        final i = int.tryParse(e.key);
        if (i == null || !plan.by.containsKey(i)) continue;
        if (e.value is Map) {
          plan.by[i] = AdhanChoice.fromJson(Map<String, dynamic>.from(e.value as Map), migrate: !m.containsKey('cat'));
        }
      }
    } catch (_) {}
    return plan;
  }

  /// The five prayers on, for a reader who has never chosen anything: he asked
  /// for the adhan to play at the prayer, so the first build he opens must not
  /// arrive with all five silently switched off. A reader who has chosen, even
  /// if he chose everything off, is left exactly as he left it.
  bool defaultsOnIfUntouched() {
    if (!fresh) return false;
    for (final i in kAdhanPrayers) {
      if (i == kSunrise) continue;
      by[i]?.on = true;
    }
    fresh = false;
    return true;
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode(<String, dynamic>{
        'cat': kMuezzinin.length,
        for (final e in by.entries) '${e.key}': e.value.toJson(),
      }),
    );
  }
}

/// Arabic-Indic digits for the Arabic interface, plain digits everywhere else.
String adhanDigits(String s) {
  if (gLang != 'ar') return s;
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final v = int.tryParse(ch);
    b.write(v == null ? ch : ar[v]);
  }
  return b.toString();
}

/// The time as the prayer screen writes it: ٥:١٢ م.
String adhanClock(DateTime at) {
  final h24 = at.hour;
  final h = h24 % 12 == 0 ? 12 : h24 % 12;
  final m = at.minute.toString().padLeft(2, '0');
  return '${adhanDigits('$h:$m')} ${t(h24 < 12 ? 'ص' : 'م')}';
}

/// The shade's own words. Every notification is written in Arabic whatever the
/// app's language is set to: it is his app, and the shade is the one place a
/// half-translated line would look wrong.
String arDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final v = int.tryParse(ch);
    b.write(v == null ? ch : ar[v]);
  }
  return b.toString();
}

String arClock(DateTime at) {
  final h24 = at.hour;
  final h = h24 % 12 == 0 ? 12 : h24 % 12;
  final m = at.minute.toString().padLeft(2, '0');
  return '${arDigits('$h:$m')} ${h24 < 12 ? 'ص' : 'م'}';
}

String arMinutes(int n) => '${arDigits('$n')} ${n == 1 ? 'دقيقة' : 'دقائق'}';

/// "٥ دقائق" / "5 minutes".
String adhanMinutes(int n) => '${adhanDigits('$n')} ${t(n == 1 ? 'دقيقة' : 'دقائق')}';

/// The local copy of a recording: fetched once, then the phone has it.
class AdhanAudio {
  AdhanAudio._();

  /// Where the copies live. Left null on the phone, where it is the app's own
  /// support folder; a test can point it somewhere writable.
  static String? rootOverride;

  static Future<Directory> dir() async {
    final root = rootOverride ?? (await getApplicationSupportDirectory()).path;
    final d = Directory('$root/adhan');
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// One name per muezzin and recording, with the recording's own extension so
  /// the player recognises it.
  static String nameFor(AdhanChoice c) {
    final tail = c.track.url.split('/').last;
    final dot = tail.lastIndexOf('.');
    final ext = dot > 0 && tail.length - dot <= 6 ? tail.substring(dot) : '.mp3';
    return 'a${c.mu}_${c.ti}$ext';
  }

  /// The file if it is already on the device, else null.
  static Future<String?> existing(AdhanChoice c) async {
    try {
      final f = File('${(await dir()).path}/${nameFor(c)}');
      return f.existsSync() && f.lengthSync() > 20000 ? f.path : null;
    } catch (_) {
      return null;
    }
  }

  /// Downloads the recording when it is not on the device yet. Returns the path,
  /// or null when it could not be fetched: the alarm still goes out, it just
  /// carries the notification without the voice.
  static Future<String?> ensure(AdhanChoice c) async {
    final have = await existing(c);
    if (have != null) return have;
    try {
      final d = await dir();
      final r = await http.get(Uri.parse(c.track.url), headers: const {'User-Agent': kAudioUA});
      if (r.statusCode != 200 || r.bodyBytes.length < 20000) return null;
      final f = File('${d.path}/${nameFor(c)}');
      final part = File('${f.path}.part');
      await part.writeAsBytes(r.bodyBytes, flush: true);
      if (f.existsSync()) f.deleteSync();
      await part.rename(f.path);
      return f.path;
    } catch (_) {
      return null;
    }
  }
}

/// One alarm as the Android side receives it.
Map<String, dynamic> _alarm({
  required int at,
  required int kind,
  required String title,
  required String body,
  required bool day,
  String? path,
  String? url,
  String? fallback,
}) =>
    <String, dynamic>{
      'at': at,
      'kind': kind,
      'title': title,
      'body': body,
      'day': day,
      'path': path,
      'url': url,
      'fb': fallback,
    };

/// One reading of the phone's own player: where the voice is, how long the
/// recording runs, whether it is coming out right now, and whether it can be
/// moved. Reported by the service that is actually playing, never guessed.
class AdhanPlay {
  const AdhanPlay({
    required this.pos,
    required this.dur,
    required this.playing,
    required this.seekable,
    this.loading = false,
    this.failed = false,
    this.key = '',
  });
  final Duration pos;
  final Duration dur;
  final bool playing;
  final bool seekable;

  /// True while the phone is still fetching the recording: the bar is up and the
  /// voice is coming, but there is nothing to move yet.
  final bool loading;

  /// True when the recording never reached the phone on any address it was
  /// given. The bar says so and offers another try instead of spinning.
  final bool failed;

  /// The address of the recording this belongs to, so a bar can tell whether
  /// what is playing is still the piece it started.
  final String key;
}

/// The bridge to the alarm, notification and playback code on the phone.
class AdhanAlarms {
  AdhanAlarms._();

  static const MethodChannel ch = MethodChannel('quranrooms/adhan');

  /// What the phone currently allows. Both are true off Android, where nothing
  /// of this exists.
  static Future<Map<String, bool>> status() async {
    try {
      final r = await ch.invokeMethod<Map<Object?, Object?>>('status');
      return <String, bool>{'notif': r?['notif'] != false, 'exact': r?['exact'] != false};
    } catch (_) {
      return <String, bool>{'notif': true, 'exact': true};
    }
  }

  /// What the phone itself says about notifications: permission, the channels,
  /// exact alarms, battery, the next alarm and how the last post ended.
  static Future<Map<String, Object?>> diag() async {
    try {
      final r = await ch.invokeMethod<Map<Object?, Object?>>('diag');
      return <String, Object?>{for (final e in (r ?? const <Object?, Object?>{}).entries) '${e.key}': e.value};
    } catch (_) {
      return <String, Object?>{};
    }
  }

  /// Posts one real notification now and returns the same reading, so the
  /// screen can show what the phone did with it.
  static Future<Map<String, Object?>> test() async {
    try {
      final r = await ch.invokeMethod<Map<Object?, Object?>>('test');
      return <String, Object?>{for (final e in (r ?? const <Object?, Object?>{}).entries) '${e.key}': e.value};
    } catch (_) {
      return <String, Object?>{};
    }
  }

  /// Posts the next-prayer card itself, right now, through the same path the
  /// standing line uses. If this one arrives and the standing one does not, the
  /// card is fine and the timing is what needs looking at.
  static Future<Map<String, Object?>> testNext() async {
    try {
      final r = await ch.invokeMethod<Map<Object?, Object?>>('testNext');
      return <String, Object?>{for (final e in (r ?? const <Object?, Object?>{}).entries) '${e.key}': e.value};
    } catch (_) {
      return <String, Object?>{};
    }
  }

  /// Asks for the notification permission. Returns whether it is allowed after
  /// the answer.
  static Future<bool> askNotifications() async {
    try {
      return await ch.invokeMethod<bool>('askNotifications') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// The phone's own notification switch for the app, for when the ask has
  /// already been answered no and the system will not show the dialog again.
  static Future<void> openNotifSettings() async {
    try {
      await ch.invokeMethod<void>('openNotifSettings');
    } catch (_) {}
  }

  /// The phone's battery settings: the list where the app is allowed to run
  /// without optimisation, which is what keeps the alarm alive on Samsung.
  static Future<void> openBatterySettings() async {
    try {
      await ch.invokeMethod<void>('openBatterySettings');
    } catch (_) {}
  }

  /// The screen where the phone lets the app schedule exact alarms.
  static Future<void> openExactSettings() async {
    try {
      await ch.invokeMethod<void>('openExactSettings');
    } catch (_) {}
  }

  /// Whether the standing «الصلاة القادمة» line stays in the shade all day.
  static Future<bool> nextStrip() async {
    try {
      return await ch.invokeMethod<bool>('nextStrip') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Puts the next-prayer card back in the shade now. It is his to swipe away,
  /// so opening the app is what brings it back.
  static Future<void> stripNow() async {
    try {
      await ch.invokeMethod<void>('stripNow');
    } catch (_) {}
  }

  /// Turns that line on or off, now and for the next sync.
  static Future<bool> setNextStrip(bool on) async {
    try {
      return await ch.invokeMethod<bool>('nextPrayer', <String, dynamic>{'on': on}) ?? on;
    } catch (_) {
      return on;
    }
  }

  /// A rehearsal of the adhan: the same player, with the voice streamed from the
  /// catalogue. Nothing is saved and nothing is scheduled, and starting one stops
  /// whatever was playing.
  ///
  /// [notify] puts the adhan's own notification up with it. The prayer screen
  /// wants that, because the rehearsal is showing what the prayer will look
  /// like. The adhan lists do not: there he is only listening to a recording.
  static Future<void> preview({
    required String url,
    required String name,
    required bool day,
    bool notify = true,
    String key = '',
  }) async {
    try {
      await ch.invokeMethod<void>('preview', <String, dynamic>{
        'url': url,
        'name': name,
        'day': day,
        'notify': notify,
        // What the screen asked for, kept apart from the address that carries
        // it: a copy on the device must not look like a different recording.
        'key': key,
      });
    } catch (_) {}
  }

  /// Stops an adhan that is playing.
  static Future<void> stop() async {
    try {
      await ch.invokeMethod<void>('stop');
    } catch (_) {}
  }

  /// Where the rehearsal's voice is right now, straight from the phone that is
  /// playing it. Null when nothing is playing.
  static Future<AdhanPlay?> playback() async {
    try {
      final r = await ch.invokeMethod<Map<Object?, Object?>>('playback');
      if (r == null || r['active'] != true) return null;
      int n(String k) => (r[k] as num?)?.toInt() ?? 0;
      return AdhanPlay(
        pos: Duration(milliseconds: n('pos')),
        dur: Duration(milliseconds: n('dur')),
        playing: r['playing'] == true,
        seekable: r['seekable'] == true,
        loading: r['loading'] == true,
        failed: r['failed'] == true,
        key: (r['key'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  /// Moves the rehearsal's voice. Returns false when the phone would not do it,
  /// so the bar never shows a jump that did not happen.
  static Future<bool> control(String what, {Duration? at}) async {
    try {
      return await ch.invokeMethod<bool>('control', <String, dynamic>{
            'what': what,
            'ms': at?.inMilliseconds ?? 0,
          }) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Writes the coming days' alarms for every prayer that has something set.
  /// Returns how many alarms are now waiting.
  static Future<int> sync({
    required PrayerPlace place,
    required PMethod method,
    required bool hanafi,
    required AdhanPlan plan,
    DateTime? now,
  }) async {
    final alarms = <Map<String, dynamic>>[];
    try {
      final at = now ?? DateTime.now();
      final zone = zoneOf(place);
      final localNow = tz.TZDateTime.from(at, zone);
      for (var d = 0; d < kAdhanDays; d++) {
        final day = DateTime(localNow.year, localNow.month, localNow.day + d);
        final times = computeDay(place, day, method, hanafi: hanafi);
        final list = times.all;
        for (final i in kAdhanPrayers) {
          final c = plan.by[i];
          if (c == null || c.quiet) continue;
          final time = list[i];
          final dayLook = !time.isBefore(list[1]) && time.isBefore(list[4]);
          final who = kPrayerKeys[i];
          if (c.on && time.isAfter(at)) {
            if (i == kSunrise) {
              // Sunrise is a message, not a call: it says the fajr time is over
              // and nothing is played.
              alarms.add(_alarm(
                at: time.millisecondsSinceEpoch,
                kind: 0,
                title: 'انتهى وقت الفجر',
                body: '$who · ${arClock(time)}',
                day: true,
                path: null,
              ));
            } else {
              final path = await AdhanAudio.existing(c);
              alarms.add(_alarm(
                at: time.millisecondsSinceEpoch,
                kind: 1,
                title: 'الأذان الآن · $who',
                body: '${c.muezzin.name} · ${arClock(time)}',
                day: dayLook,
                path: path,
                // The recording on the phone is what plays. This is the same
                // recording's address, so an alarm whose copy never arrived
                // still has a voice instead of firing in silence.
                url: c.track.url,
                // If that address ever goes dead, the phone plays the first
                // recording in the catalogue instead of nothing at all.
                fallback: kMuezzinin.first.tracks.first.url,
              ));
            }
          }
          if (c.lead > 0 && i != kSunrise) {
            final pre = time.subtract(Duration(minutes: c.lead));
            if (pre.isAfter(at)) {
              alarms.add(_alarm(
                at: pre.millisecondsSinceEpoch,
                kind: 0,
                title: 'فاضل ${arMinutes(c.lead)} على $who',
                body: '$who · ${arClock(time)}',
                day: !pre.isBefore(list[1]) && pre.isBefore(list[4]),
                path: null,
              ));
            }
          }
        }
      }
      // The next-prayer notification: every coming prayer, whether or not it
      // has an adhan set, so the phone can always say which one is next.
      final times = <Map<String, dynamic>>[];
      for (var d = 0; d < kAdhanDays; d++) {
        final day = DateTime(localNow.year, localNow.month, localNow.day + d);
        final list = computeDay(place, day, method, hanafi: hanafi).all;
        // Day and night marks, so the card changes with the real clock: the
        // day starts at sunrise and ends at maghrib. kind 2 is only a mark,
        // it is never shown as a prayer.
        for (final e in <MapEntry<int, bool>>[MapEntry(1, true), MapEntry(4, false)]) {
          final mark = list[e.key];
          if (!mark.isAfter(at)) continue;
          times.add(<String, dynamic>{'at': mark.millisecondsSinceEpoch, 'kind': 2, 'title': '', 'body': '', 'day': e.value});
        }
        for (final i in kAdhanPrayers) {
          if (i == kSunrise) continue;
          final time = list[i];
          if (!time.isAfter(at)) continue;
          times.add(<String, dynamic>{
            'at': time.millisecondsSinceEpoch,
            'title': 'الصلاة القادمة · ${kPrayerKeys[i]}',
            'body': arClock(time),
            'day': !time.isBefore(list[1]) && time.isBefore(list[4]),
          });
        }
      }
      final strip = (await SharedPreferences.getInstance()).getBool(kNextStripKey) ?? true;
      await ch.invokeMethod<void>('sync', <String, dynamic>{
        'alarms': alarms,
        'times': times,
        'next': strip,
        'channels': <String, String>{'pre': 'التنبيه قبل الصلاة', 'adhan': 'الأذان'},
        'rtl': true,
      });
    } catch (_) {}
    return alarms.length;
  }

  static const String _askedKey = 'adhan_asked_v1';

  /// Whether the app has already asked for the notification permission. Asked
  /// once, the first time the prayer screen opens with a place set.
  static Future<bool> asked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_askedKey) ?? false;
    } catch (_) {
      return true;
    }
  }

  static Future<void> markAsked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_askedKey, true);
    } catch (_) {}
  }

  /// Reads what is saved and writes the alarms again. Called when the app comes
  /// back to the front, so a phone that is only opened once a week still has its
  /// prayers covered.
  static Future<void> syncFromSaved() async {
    try {
      final s = await PrayerSettings.load();
      final place = s.place;
      if (place == null) return;
      final plan = await AdhanPlan.load();
      await sync(place: place, method: s.effectiveMethod(), hanafi: s.hanafi, plan: plan);
    } catch (_) {}
  }

  /// Keeps the alarms fresh while the app is alive: every return to the front
  /// rewrites the coming days.
  static AppLifecycleListener? _life;

  static void watchLifecycle() {
    if (_life != null) return;
    _life = AppLifecycleListener(onResume: () {
      unawaited(syncFromSaved());
      unawaited(stripNow());
    });
    unawaited(syncFromSaved());
    unawaited(stripNow());
  }
}
