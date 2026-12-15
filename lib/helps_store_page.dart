import 'package:flutter/material.dart';

import 'call_cards.dart';
import 'coins_pill.dart';
import 'helps.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop, prefs;
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// Where the coins go: the five helps, priced, with a way to buy each one.
///
/// It opens from التحديات and from nowhere else — there is no store tab and no
/// store on the home screen. Buying adds to the same counts the strip shows, so
/// a help bought here is in the round on the next tap.
class HelpsStorePage extends StatefulWidget {
  const HelpsStorePage({super.key, this.poolOverride});

  /// A pool to show instead of reading one. Only a render sets it; the app
  /// always reads the real counter from the server.
  final CardPoolState? poolOverride;

  @override
  State<HelpsStorePage> createState() => _HelpsStorePageState();
}

class _HelpsStorePageState extends State<HelpsStorePage> {
  /// The app's own allowance of call minutes this month, read from the server
  /// when the store opens. Null until it arrives, or when it cannot be read.
  CardPoolState? _pool;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    final fixed = widget.poolOverride;
    if (fixed != null) {
      _pool = fixed;
      _asked = true;
      return;
    }
    _readPool();
  }

  Future<void> _readPool() async {
    final pool = await fetchCardPool();
    if (!mounted) return;
    setState(() {
      _pool = pool;
      _asked = true;
    });
  }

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
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
                  children: [
                    _Section(t('كروت المكالمات')),
                    _PoolLine(pool: _pool, asked: _asked, onRetry: _readPool),
                    // The longest card at the top, the five-minute one at the
                    // bottom: the list reads as a ladder.
                    for (final tier in kCallCards.reversed) ...[
                      _CallCardTile(
                        tier: tier,
                        pool: _pool,
                        onBought: _readPool,
                      ),
                      const SizedBox(height: 10),
                    ],
                    ValueListenableBuilder<List<OwnedCard>>(
                      valueListenable: callCards,
                      builder: (c, mine, _) {
                        if (mine.isEmpty) return const SizedBox.shrink();
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Section(t('كروتك')),
                            for (final card in mine) ...[
                              _OwnedCardTile(card: card),
                              const SizedBox(height: 8),
                            ],
                            const SizedBox(height: 6),
                          ],
                        );
                      },
                    ),
                    _Section(t('المساعدات')),
                    for (final help in kHelps) ...[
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
class _PoolLine extends StatelessWidget {
  const _PoolLine({
    required this.pool,
    required this.asked,
    required this.onRetry,
  });

  final CardPoolState? pool;
  final bool asked;
  final VoidCallback onRetry;

  static const List<String> _months = <String>[
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];

  static String _date(DateTime d) =>
      '${arDigits(d.day)} ${_months[d.month - 1]} ${arDigits(d.year)}';

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final open = pool != null && pool!.left > 0;
    final tone = open ? gold : const Color(0xFFE86A5F);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Row(
        children: [
          Icon(
            open ? Icons.autorenew_rounded : Icons.hourglass_disabled_rounded,
            size: 15,
            color: tone.withValues(alpha: .8),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              !asked
                  ? t('بنجيب حالة الكروت…')
                  : pool == null
                  ? t('مش قادرين نوصل للكروت دلوقتي')
                  : open
                  ? '${t('تجديد الكروت يوم')} ${_date(pool!.renewsAt)}'
                  : '${t('الكروت مقفولة دلوقتي — استنى شوية')} · '
                        '${t('تجديد الكروت يوم')} ${_date(pool!.renewsAt)}',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                fontWeight: FontWeight.w700,
                color: p.text.withValues(alpha: .65),
              ),
            ),
          ),
          if (pool == null && asked)
            GestureDetector(
              onTap: onRetry,
              behavior: HitTestBehavior.opaque,
              child: Text(
                t('جرب تاني'),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: gold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One call card on the shelf: its minutes, its colour, its price and a way to
/// buy it. Buying makes a code, and the code goes to his cards.
class _CallCardTile extends StatelessWidget {
  const _CallCardTile({
    required this.tier,
    required this.pool,
    required this.onBought,
  });
  final CallCard tier;
  final CardPoolState? pool;
  final VoidCallback onBought;

  bool get _open => pool != null && pool!.left >= pool!.costOf(tier.minutes);

  Future<void> _buy(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    void say(String line) => messenger.showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), content: Text(line)),
    );
    if (coinBalance.value < tier.price) {
      say(t('الكوينز مش كفاية'));
      return;
    }
    if (!_open) {
      say(t('استنى شوية'));
      return;
    }
    // The minutes come out of the app's pool on the server; the code that
    // comes back is the card.
    final code = await issueCardCode(tier.minutes);
    if (code == null) {
      say(t('استنى شوية'));
      onBought();
      return;
    }
    final made = addIssuedCard(tier, code, prefs: prefs);
    say(
      made == null
          ? t('الكوينز مش كفاية')
          : '${t('اتعمل كارت')} · ${made.code}',
    );
    onBought();
  }

  @override
  Widget build(BuildContext context) {
    final open = _open;
    return Opacity(
      opacity: open ? 1 : .55,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
            colors: [tier.top, tier.bottom],
          ),
          border: Border.all(color: tier.ink.withValues(alpha: .35)),
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tier.ink.withValues(alpha: .14),
                border: Border.all(color: tier.ink.withValues(alpha: .45)),
              ),
              child: Icon(Icons.call_rounded, size: 22, color: tier.ink),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t(tier.name),
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: tier.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  ValueListenableBuilder<List<OwnedCard>>(
                    valueListenable: callCards,
                    builder: (c, mine, _) {
                      final have = mine.where((e) => e.id == tier.id).length;
                      return Text(
                        have == 0
                            ? t('مكالمة صوتية بالدقايق')
                            : '${t('عندك')} ${arDigits(have)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: tier.ink.withValues(alpha: .72),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                CoinPrice(coins: tier.price, height: 22),
                const SizedBox(height: 6),
                ValueListenableBuilder<int>(
                  valueListenable: coinBalance,
                  builder: (c, coins, _) {
                    final enough = coins >= tier.price && _open;
                    return GestureDetector(
                      onTap: () => _buy(context),
                      behavior: HitTestBehavior.opaque,
                      child: Opacity(
                        opacity: enough ? 1 : .5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: tier.ink,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!open) ...[
                                Icon(
                                  Icons.lock_outline_rounded,
                                  size: 13,
                                  color: tier.bottom,
                                ),
                                const SizedBox(width: 4),
                              ],
                              Text(
                                open ? t('شراء') : t('مقفول'),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: tier.bottom,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A card he already owns: its code, and how much of it is left.
class _OwnedCardTile extends StatelessWidget {
  const _OwnedCardTile({required this.card});
  final OwnedCard card;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final tier = card.tier;
    final ink = tier?.ink ?? gold;
    final frac = card.minutes <= 0 ? 0.0 : (card.left / card.minutes);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: ink.withValues(alpha: .06),
        border: Border.all(color: ink.withValues(alpha: .30)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.confirmation_number_outlined, size: 18, color: ink),
              const SizedBox(width: 8),
              Text(
                t(tier?.name ?? ''),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: p.text,
                ),
              ),
              const Spacer(),
              Text(
                '${arDigits(card.left)} ${t('دقيقة متبقية')}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                t('الكود'),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: p.text.withValues(alpha: .5),
                ),
              ),
              const SizedBox(width: 8),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  card.code,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                    color: ink,
                  ),
                ),
              ),
              const Spacer(),
              if (tier != null) CoinPrice(coins: tier.price, height: 18),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Stack(
              children: [
                Container(height: 4, color: ink.withValues(alpha: .16)),
                FractionallySizedBox(
                  widthFactor: frac.clamp(0.0, 1.0),
                  child: Container(
                    height: 4,
                    color: ink.withValues(alpha: .85),
                  ),
                ),
              ],
            ),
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
