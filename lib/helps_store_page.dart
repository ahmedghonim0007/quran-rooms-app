import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'design/frame_spec.dart';
import 'design/frames.dart';
import 'helps.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop, prefs, ownedFrames, userFrame, coinBalance;
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// The store, in two places.
///
/// [MainStorePage] is the one he reaches from the coin pill on the home screen
/// and from the store tile: call cards in a grid, and under them the ticket for
/// the big competition. Nothing else — the round helps are not sold here.
///
/// [HelpsStorePage] is the one inside التحديات: the four round helps, and
/// nothing else. Each store holds only what belongs to the place it opens
/// from, so there is exactly one place to buy a ticket.
class MainStorePage extends StatelessWidget {
  const MainStorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              _Top(title: t('المتجر')),
              Expanded(
                child: ValueListenableBuilder<Set<String>>(
                  valueListenable: ownedFrames,
                  builder: (c, owned, _) => ValueListenableBuilder<String>(
                    valueListenable: userFrame,
                    builder: (c2, active, __) => ListView(
                      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                      children: [
                        _Section(t('الإطارات')),
                        _FrameGrid(owned: owned, active: active),
                        const SizedBox(height: 10),
                        _Section(t('تذاكر')),
                        _HelpCard(help: kTicketHelp),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// كل إطارات المتجر: صورة الإطار نفسه حوالين الصورة الشخصية، ورقمه وسعره.
class _FrameGrid extends StatelessWidget {
  const _FrameGrid({required this.owned, required this.active});

  final Set<String> owned;
  final String active;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final all = FrameSpec.byId.values.toList()
      ..sort((a, b) => a.price.compareTo(b.price));
    if (all.isEmpty) return const SizedBox.shrink();
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.78,
      ),
      itemCount: all.length,
      itemBuilder: (c, i) {
        final f = all[i];
        final mine = owned.contains(f.id);
        final worn = active == f.id;
        return InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _tap(context, f, mine, worn),
          child: Container(
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: worn ? p.accent : p.line(.10),
                width: worn ? 1.6 : 1,
              ),
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: framedAvatar(
                      frameId: f.id,
                      size: 72,
                      child: const SizedBox.shrink(),
                    ),
                  ),
                ),
                Text(
                  arDigits('${f.number}'),
                  style: TextStyle(fontSize: 11, color: p.text2),
                ),
                const SizedBox(height: 3),
                worn
                    ? Text(
                        t('مستخدم'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: p.accent,
                        ),
                      )
                    : mine
                    ? Text(
                        t('استخدام'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      )
                    : CoinPrice(coins: f.price, height: 15),
              ],
            ),
          ),
        );
      },
    );
  }

  void _tap(BuildContext context, FrameSpec f, bool mine, bool worn) {
    final p = context.p;
    if (worn) return;
    if (mine) {
      userFrame.value = f.id;
      return;
    }
    if (coinBalance.value < f.price) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: p.surface,
          content: Text(
            t('مش معاك كوينز كفاية للإطار ده'),
            style: TextStyle(color: p.text, fontSize: 12.5),
          ),
        ),
      );
      return;
    }
    coinBalance.value -= f.price;
    ownedFrames.value = <String>{...ownedFrames.value, f.id};
    userFrame.value = f.id;
  }
}

/// The helps, sold inside التحديات and nowhere else.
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
              _Top(title: t('المساعدات')),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                  children: [
                    // The title already says المساعدات, so the list starts
                    // straight away instead of repeating it.
                    const SizedBox(height: 6),
                    for (final help in kRoundHelps) ...[
                      _HelpCard(help: help),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// His cards, on their own page: reachable from the profile as well as the
/// store, and both read the same list.
class _Top extends StatelessWidget {
  const _Top({required this.title});

  final String title;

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
              title,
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

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3),
              color: gold.withValues(alpha: .7),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w900,
              color: p.text.withValues(alpha: .9),
            ),
          ),
        ],
      ),
    );
  }
}

/// The line above the cards: when they renew, and whether they are open now.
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
                      '${t('عندك')} ${arDigits(have)}',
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
