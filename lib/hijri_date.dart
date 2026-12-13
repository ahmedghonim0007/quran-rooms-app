import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_text.dart' show arDigits;

/// The Gregorian months as Arabic writes them, and the weekdays.
const List<String> kArabicMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

const List<String> kArabicWeekdays = [
  'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
];

/// The Hijri day he sees can be a day off the calculated calendar: Egypt
/// sights the moon, and the Umm al-Qura calendar is a calculation. He sets the
/// difference once and it holds everywhere the date is shown.
class HijriShift extends ValueNotifier<int> {
  HijriShift._() : super(0);

  static final HijriShift i = HijriShift._();
  static const String key = 'hijri_shift';

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      value = (p.getInt(key) ?? 0).clamp(-2, 2);
    } catch (_) {
      // No storage (a harness): the calculated calendar is the default.
    }
  }

  Future<void> set(int days) async {
    value = days.clamp(-2, 2);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt(key, value);
    } catch (_) {}
  }
}

/// The date the header shows: the day itself, in both calendars.
class DayDate {
  DayDate(this.day, {int shift = 0}) {
    HijriCalendar.setLocal('ar');
    final d = day.add(Duration(days: shift));
    final h = HijriCalendar.fromDate(d);
    hijriDay = h.hDay;
    hijriMonth = h.hMonth;
    hijriYear = h.hYear;
    hijriMonthName = h.longMonthName;
  }

  final DateTime day;
  late final int hijriDay, hijriMonth, hijriYear;
  late final String hijriMonthName;

  String get weekday => kArabicWeekdays[day.weekday - 1];
  String get monthName => kArabicMonths[day.month - 1];

  /// «الأحد ١٣ ديسمبر ٢٠٢٦»
  String get gregorian => '$weekday ${arDigits(day.day)} $monthName ${arDigits(day.year)}';

  /// «٤ رجب ١٤٤٨هـ»
  String get hijri => '${arDigits(hijriDay)} $hijriMonthName ${arDigits(hijriYear)}هـ';
}
