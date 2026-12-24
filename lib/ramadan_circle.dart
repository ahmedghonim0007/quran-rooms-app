import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'adhan_plan.dart' show arDigits;
import 'theme.dart';

/// The first day of the next Ramadan, as the calendar puts it. The sighting can
/// move it by a day, which is why the circle counts down and never says the
/// month has begun: «باقي» is true either way, and the app does not claim a
/// night the moon has not announced.
final DateTime kNextRamadan = DateTime(2027, 2, 8);

/// The days left to Ramadan, never below zero.
int ramadanDaysLeft([DateTime? now]) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final d = kNextRamadan.difference(today).inDays;
  return d < 0 ? 0 : d;
}

/// Ramadan, as a round beside the station card: a crescent, the number of days
/// left, and the year it belongs to. It wears the look's gold ring and takes
/// the accent for its own, so it sits beside the card as part of the same page.
class RamadanCircle extends StatelessWidget {
  const RamadanCircle({super.key, this.diameter = 96});

  final double diameter;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final left = ramadanDaysLeft();
    final gold = p.gold?.first ?? p.accent;
    final inner = diameter - 10;
    return SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // The ring, and behind it the look's own breath of colour.
          Container(
            width: diameter,
            height: diameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                colors: [gold.withValues(alpha: .95), gold.withValues(alpha: .35), gold.withValues(alpha: .95)],
              ),
            ),
          ),
          Container(
            width: inner,
            height: inner,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              // The look's own panel inside the ring, so the round belongs to
              // the look it sits in instead of holding a fixed green.
              color: p.surface,
              border: Border.all(color: p.line(.06)),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.nightlight_round, size: diameter * .20, color: gold),
              SizedBox(height: diameter * .03),
              Text(
                arDigits('$left'),
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: diameter * .27,
                  height: 1,
                  fontWeight: FontWeight.w800,
                  color: p.text,
                ),
              ),
              SizedBox(height: diameter * .02),
              Text(
                'يوم لرمضان',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: diameter * .105,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: p.accent,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
