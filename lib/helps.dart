import 'package:flutter/material.dart';

import 'coins_pill.dart';

/// The helps a player buys with the coins the quiz pays and keeps. They live
/// inside التحديات: the strip at the top of that screen shows what he owns, a
/// help is used inside a round, and التحديات's own store sells them. The ticket
/// for the big competition is not one of them: it is sold in the store on the
/// home screen, with the call cards.
class Help {
  const Help(this.id, this.name, this.price, this.line);
  final String id;
  final String name;
  final int price;

  /// One line on the buy card: what the help does.
  final String line;
}

/// The four that are used inside a round. These are what التحديات sells, and
/// what the strip at the top of that screen counts.
const List<Help> kRoundHelps = <Help>[
  Help('double', 'مضاعف النقاط', 500, 'نقاطك تتضاعف ٦٠ ثانية'),
  Help('fifty', '50:50', 400, 'يشيل إجابتين غلط من السؤال'),
  Help('time', 'وقت إضافي', 300, '١٠ ثواني زيادة للسؤال'),
  Help('skip', 'تخطي سؤال', 200, 'يعدّي السؤال من غير خسارة'),
];

/// The ticket for the big competition. It is sold in the store on the home
/// screen, where the call cards are, not inside التحديات: one ticket, one place
/// to buy it.
const Help kTicketHelp = Help(
  'ticket',
  'تذكرة المسابقة الكبيرة',
  1000,
  'تدخلك المسابقة الكبيرة لما تفتح',
);

/// Everything that can be bought, the ticket first.
final List<Help> kHelps = <Help>[kTicketHelp, ...kRoundHelps];

Help? helpById(String id) {
  for (final h in kHelps) {
    if (h.id == id) return h;
  }
  return null;
}

/// How many of each help the player holds. Zero is a real state and shows as 0.
final ValueNotifier<Map<String, int>> helps = ValueNotifier<Map<String, int>>(
  <String, int>{},
);

void loadHelps(dynamic prefs) {
  try {
    final raw = (prefs?.getString('helps_owned') as String?) ?? '';
    final out = <String, int>{};
    for (final part in raw.split(',')) {
      if (part.isEmpty) continue;
      final bits = part.split(':');
      if (bits.length != 2) continue;
      final n = int.tryParse(bits[1]) ?? 0;
      if (n > 0) out[bits[0]] = n;
    }
    helps.value = out;
  } catch (_) {}
}

void saveHelps(dynamic prefs) {
  prefs?.setString(
    'helps_owned',
    helps.value.entries
        .where((e) => e.value > 0)
        .map((e) => '${e.key}:${e.value}')
        .join(','),
  );
}

int helpCount(String id) => helps.value[id] ?? 0;

/// Buys one with the coins he earned. Returns false when the coins are short,
/// and takes nothing in that case.
bool buyHelp(Help h) {
  if (coinBalance.value < h.price) return false;
  coinBalance.value -= h.price;
  helps.value = <String, int>{...helps.value, h.id: helpCount(h.id) + 1};
  return true;
}

/// Spends one from what he owns. False when he holds none.
bool spendHelp(String id) {
  final n = helpCount(id);
  if (n <= 0) return false;
  final next = <String, int>{...helps.value};
  if (n == 1) {
    next.remove(id);
  } else {
    next[id] = n - 1;
  }
  helps.value = next;
  return true;
}

/// One help as a small chip: its picture and how many he holds. The picture is
/// a slot at `assets/helps/<id>.png` — the 3D icons are his, so nothing is drawn
/// here; a slot without its file stays a quiet gold disc.
class HelpChip extends StatelessWidget {
  const HelpChip({
    super.key,
    required this.help,
    required this.count,
    this.onTap,
    this.size = 30,
    this.highlight = false,
  });

  final Help help;
  final int count;
  final VoidCallback? onTap;
  final double size;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFE0C48C);
    final empty = count <= 0;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Opacity(
        opacity: empty ? .55 : 1,
        child: Container(
          padding: EdgeInsetsDirectional.only(
            start: size * .10,
            end: size * .26,
            top: size * .08,
            bottom: size * .08,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(size),
            color: highlight
                ? gold.withValues(alpha: .18)
                : Colors.white.withValues(alpha: .06),
            border: Border.all(
              color: gold.withValues(alpha: highlight ? .70 : .32),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: size * .82,
                height: size * .82,
                child: Image.asset(
                  'assets/helps/${help.id}.png',
                  fit: BoxFit.contain,
                  errorBuilder: (c, e, st) => Center(
                    child: Container(
                      width: size * .62,
                      height: size * .62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: gold.withValues(alpha: .18),
                        border: Border.all(color: gold.withValues(alpha: .40)),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: size * .16),
              Text(
                '$count'.replaceAllMapped(
                  RegExp(r'[0-9]'),
                  (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
                ),
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: size * .42,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  color: const Color(0xFFF3EAD6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
