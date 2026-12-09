import 'package:adhan_dart/adhan_dart.dart';

void main() {
  // Cairo
  final coords = Coordinates(30.0444, 31.2357);
  final params = CalculationMethodParameters.egyptian();
  for (final d in [
    DateTime(2026, 12, 9),
    DateTime(2026, 6, 21),
    DateTime(2026, 3, 20),
    DateTime(2026, 1, 15),
    DateTime(2026, 9, 1),
  ]) {
    final pt = PrayerTimes(
        date: d, coordinates: coords, calculationParameters: params);
    String f(DateTime t) {
      final l = t.toUtc().add(const Duration(hours: 2));
      return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
    }

    print('${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}'
        '  fajr=${f(pt.fajr)} sunrise=${f(pt.sunrise)} dhuhr=${f(pt.dhuhr)}'
        ' asr=${f(pt.asr)} maghrib=${f(pt.maghrib)} isha=${f(pt.isha)}');
  }
}
