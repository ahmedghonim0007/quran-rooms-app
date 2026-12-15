import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'helps.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop;
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// Where the coins go: the five helps, priced, with a way to buy each one.
///
/// It opens from التحديات and from nowhere else — there is no store tab and no
/// store on the home screen. Buying adds to the same counts the strip shows, so
/// a help bought here is in the round on the next tap.
class HelpsStorePage extends StatelessWidget {
  const HelpsStorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              const _Top(),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                  itemCount: kHelps.length,
                  separatorBuilder: (c, i) => const SizedBox(height: 10),
                  itemBuilder: (c, i) => _HelpCard(help: kHelps[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Top extends StatelessWidget {
  const _Top();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: gold.withValues(alpha: .07),
                border: Border.all(color: gold.withValues(alpha: .40)),
              ),
              child: Icon(Icons.arrow_forward_rounded, size: 19, color: gold),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              t('المتجر'),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: p.text,
              ),
            ),
          ),
          ValueListenableBuilder<int>(
            valueListenable: coinBalance,
            builder: (c, coins, _) => CoinCounterPill(coins: coins, height: 32),
          ),
        ],
      ),
    );
  }
}

class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.help});
  final Help help;

  void _buy(BuildContext context) {
    final ok = buyHelp(help);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text(ok ? t('تم الشراء') : t('الكوينز مش كفاية')),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: gold.withValues(alpha: .05),
        border: Border.all(color: gold.withValues(alpha: .22)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Image.asset(
            'assets/helps/${help.id}.png',
            width: 46,
            height: 46,
            filterQuality: FilterQuality.high,
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(help.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  t(help.line),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.25,
                    color: p.text.withValues(alpha: .62),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<Map<String, int>>(
            valueListenable: helps,
            builder: (c, mine, _) {
              final have = mine[help.id] ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // The same coin the pill and every price in the app use.
                  CoinPrice(coins: help.price, height: 24),
                  const SizedBox(height: 6),
                  ValueListenableBuilder<int>(
                    valueListenable: coinBalance,
                    builder: (c, coins, _) {
                      final enough = coins >= help.price;
                      return GestureDetector(
                        onTap: () => _buy(context),
                        behavior: HitTestBehavior.opaque,
                        child: Opacity(
                          opacity: enough ? 1 : .45,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [const Color(0xFFF3DCA4), gold],
                              ),
                            ),
                            child: Text(
                              t('شراء'),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF2A1B00),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  if (have > 0) ...[
                    const SizedBox(height: 5),
                    Text(
                      '${t('معاك')} ${arDigits(have)}',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: p.text.withValues(alpha: .55),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
