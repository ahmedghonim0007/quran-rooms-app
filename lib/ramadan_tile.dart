import 'dart:async';

import 'package:flutter/material.dart';

import 'adhan_plan.dart' show arDigits;
import 'ramadan_circle.dart' show kNextRamadan;
import 'theme.dart';

/// The small plate that sits in the station card's opening: a crescent, the
/// words «باقي على رمضان», and a live count of days, hours, minutes and
/// seconds until the month. The seconds tick on their own, so the plate is a
/// clock rather than a picture, and it counts to the same first day the round
/// beside the card counts to.
class RamadanTile extends StatefulWidget {
  const RamadanTile({super.key, this.scale = 1});

  /// The card's own scale, so the plate keeps its proportions with the card.
  final double scale;

  @override
  State<RamadanTile> createState() => _RamadanTileState();
}

class _RamadanTileState extends State<RamadanTile> {
  Timer? _timer;
  Duration _left = Duration.zero;

  @override
  void initState() {
    super.initState();
    _tick();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    final d = kNextRamadan.difference(DateTime.now());
    final next = d.isNegative ? Duration.zero : d;
    if (!mounted) return;
    setState(() => _left = next);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final k = widget.scale;
    final gold = p.gold?.first ?? p.accent;
    final cells = <List<String>>[
      ['${_left.inDays}', 'أيام'],
      ['${_left.inHours % 24}', 'ساعات'],
      ['${_left.inMinutes % 60}', 'دقايق'],
      ['${_left.inSeconds % 60}', 'ثواني'],
    ];
    // The card lays its own stack out left to right, so the plate states its
    // direction once: days first from the right, then hours, minutes, seconds.
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
      // More room on the left: the bite's curve takes a bite out of that
      // corner, and the seconds cell has to stand clear of it.
      padding: EdgeInsets.symmetric(horizontal: 18 * k, vertical: 10 * k),
      decoration: BoxDecoration(
        // The plate is the look's own panel, a step above the card's ground,
        // so it reads as a raised tile in every look instead of a fixed green.
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: p.dark
              ? [Color.alphaBlend(p.tint(.05), p.raised), p.surface]
              : [p.surface, p.raised],
        ),
        // A plain rounded plate: it sits inside the card's edge, so it needs
        // no corner of the card's own.
        borderRadius: BorderRadius.all(Radius.circular(22 * k)),
        border: Border.all(color: gold.withValues(alpha: .55), width: 1.6 * k),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.nightlight_round, size: 26 * k, color: gold),
              SizedBox(width: 8 * k),
              Text(
                'باقي على رمضان',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 27 * k,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: gold,
                ),
              ),
            ],
          ),
          SizedBox(height: 10 * k),
          Row(
            children: [
              for (var i = 0; i < cells.length; i++) ...[
                if (i > 0)
                  Container(
                    width: 1 * k,
                    height: 60 * k,
                    color: gold.withValues(alpha: .22),
                  ),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        arDigits(cells[i][0]),
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 50 * k,
                          height: 1,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                      SizedBox(height: 4 * k),
                      Text(
                        cells[i][1],
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          fontFamily: 'Cairo',
                          fontSize: 25 * k,
                          height: 1,
                          fontWeight: FontWeight.w600,
                          color: gold.withValues(alpha: .85),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
      ),
    );
  }
}
