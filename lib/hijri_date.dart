import 'package:hijri/hijri_calendar.dart';

import 'quran_text.dart' show arDigits;

/// The Gregorian months as Arabic writes them, and the weekdays.
const List<String> kArabicMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

const List<String> kArabicWeekdays = [
  'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد',
];

/// How far the Hijri day for a country sits from the calculated Umm al-Qura
/// calendar.
///
/// The calculation is one calendar for everyone. Countries that sight the moon
/// can land a day either side of it, and there is no free, trustworthy source
/// that says which day each country announced. So this stays at zero: the day
/// follows the phone's own timezone (which is place-dependent), and the Hijri
/// number is the calculated one everywhere. Adding a country here is a
/// deliberate, sourced decision, never a guess.
int hijriShiftFor(String countryCode) => 0;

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
