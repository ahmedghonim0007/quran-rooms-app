import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// The station's own programme table, from the site's public interface:
/// `POST /api/RadioProgrammeSchedule/GetByDay` with `{"date":"YYYY-MM-DD"}`
/// answers ١٣٢ items for the day, each with `fromTime`, `toTime` as
/// "01:00 AM", a `title` that names the programme and the reciter, and a
/// `description`. What the card shows under the name is read from here, so the
/// line says what the station is actually carrying, never a guess.
const String kRadioScheduleUrl =
    'https://api.misrquran.gov.eg/api/RadioProgrammeSchedule/GetByDay';

class RadioSlot {
  const RadioSlot(this.from, this.to, this.title);

  final DateTime from;
  final DateTime to;
  final String title;

  bool holds(DateTime t) => !t.isBefore(from) && t.isBefore(to);
}

String _dayKey(DateTime d) =>
    'radio_sched_${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

final RegExp _time = RegExp(r'^\s*(\d{1,2}):(\d{2})\s*([AaPp][Mm])\s*$');

DateTime? _parseTime(Object? raw, DateTime day) {
  final m = _time.firstMatch('$raw');
  if (m == null) return null;
  var h = int.parse(m.group(1)!);
  final min = int.parse(m.group(2)!);
  final pm = m.group(3)!.toUpperCase() == 'PM';
  if (h == 12) h = 0;
  if (pm) h += 12;
  var t = DateTime(day.year, day.month, day.day, h, min);
  // The broadcast day opens at 01:00 and closes at 00:59 the next morning, so
  // the small hours belong to tomorrow.
  if (h < 1) t = t.add(const Duration(days: 1));
  return t;
}

List<RadioSlot> parseRadioSchedule(String body, DateTime day) {
  Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return const [];
  }
  final data = decoded is Map ? decoded['data'] : decoded;
  if (data is! List) return const [];
  final out = <RadioSlot>[];
  for (final raw in data) {
    if (raw is! Map) continue;
    final from = _parseTime(raw['fromTime'], day);
    var to = _parseTime(raw['toTime'], day);
    final title = '${raw['title'] ?? ''}'.trim();
    if (from == null || to == null || title.isEmpty) continue;
    if (!to.isAfter(from)) to = to.add(const Duration(days: 1));
    out.add(RadioSlot(from, to, title));
  }
  out.sort((a, b) => a.from.compareTo(b.from));
  return out;
}

/// One day's table: the stored copy first, so the card works with no network,
/// then the station's interface. Null when neither answers.
Future<List<RadioSlot>?> loadRadioDay(
  DateTime day, {
  http.Client? client,
  bool allowFetch = true,
}) async {
  SharedPreferences? prefs;
  try {
    prefs = await SharedPreferences.getInstance();
  } catch (_) {}
  final key = _dayKey(day);
  final stored = prefs?.getString(key);
  if (stored != null) {
    final slots = parseRadioSchedule(stored, day);
    if (slots.isNotEmpty) return slots;
  }
  if (!allowFetch) return null;
  try {
    final c = client ?? http.Client();
    final res = await c
        .post(
          Uri.parse(kRadioScheduleUrl),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'date': _isoDate(day)}),
        )
        .timeout(const Duration(seconds: 8));
    if (res.statusCode == 200) {
      final slots = parseRadioSchedule(res.body, day);
      if (slots.isNotEmpty) {
        await prefs?.setString(key, res.body);
        return slots;
      }
    }
  } catch (_) {}
  return null;
}

/// The broadcast day opens at 01:00 and closes at 00:59 the next morning, so
/// just after midnight the minute still belongs to yesterday's table. Both are
/// asked for and stitched in clock order; null only when neither answers.
Future<List<RadioSlot>?> loadRadioSchedule({
  DateTime? now,
  http.Client? client,
  bool allowFetch = true,
}) async {
  final today = now ?? DateTime.now();
  final todaySlots =
      await loadRadioDay(today, client: client, allowFetch: allowFetch) ??
          const <RadioSlot>[];
  var all = <RadioSlot>[...todaySlots];
  final opensLater =
      todaySlots.isEmpty || todaySlots.first.from.isAfter(today);
  if (opensLater) {
    final yesterday = today.subtract(const Duration(days: 1));
    final ySlots = await loadRadioDay(yesterday,
        client: client, allowFetch: allowFetch);
    if (ySlots != null) all = [...ySlots, ...all];
  }
  if (all.isEmpty) return null;
  all.sort((a, b) => a.from.compareTo(b.from));
  return all;
}

RadioSlot? radioSlotAt(List<RadioSlot>? slots, DateTime now) {
  if (slots == null) return null;
  for (final s in slots) {
    if (s.holds(now)) return s;
  }
  return null;
}

/// The station's own name, fixed on the card under its title. Ahmed wanted the
/// line to say who the station is, the same at every hour, instead of naming
/// the programme that happens to be on.
const String kStationLine = 'إذاعة جمهورية مصر العربية';

/// The line under the station's name. It no longer follows the table: it is
/// the station's name, always, with nothing in front of it.
String radioNowLine(List<RadioSlot>? slots, DateTime now) => kStationLine;
