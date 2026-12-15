import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'cosmetics.dart';
import 'i18n.dart';
import 'main.dart' show IconBox;
import 'theme.dart';

/// The shop: things other people can see. A frame around the picture and a
/// coloured title under the name, bought with the coins the quiz pays and kept
/// for good. Nothing here is needed to use the app — it is only how a player is
/// seen.
const Color kShopTop = Color(0xFF1E5044);
const Color kShopMid = Color(0xFF17403A);
const Color kShopFoot = Color(0xFF122F2B);
const Color kShopCream = Color(0xFFFBF4E4);
const Color kShopInk = Color(0xFF2B1D08);
const Color kShopGold = Color(0xFFE0C48C);

class StorePage extends StatefulWidget {
  const StorePage({super.key, this.columns = 2});
  final int columns;

  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  int _tab = 0; // 0 frames, 1 titles

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kShopFoot,
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [kShopTop, kShopMid, kShopFoot],
                  stops: [0, .55, 1],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -.85),
                  radius: 1.1,
                  colors: [kShopGold.withValues(alpha: .14), kShopGold.withValues(alpha: 0)],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  child: Row(
                    children: [
                      IconBox(
                        icon: Icons.arrow_forward_rounded,
                        onTap: () => Navigator.pop(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          t('متجر'),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: kShopCream,
                          ),
                        ),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: coinBalance,
                        builder: (c, coins, _) => CoinCounterPill(coins: coins, height: 30),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _Tab(
                        label: t('إطارات'),
                        on: _tab == 0,
                        onTap: () => setState(() => _tab = 0),
                      ),
                      const SizedBox(width: 8),
                      _Tab(
                        label: t('ألقاب'),
                        on: _tab == 1,
                        onTap: () => setState(() => _tab = 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: ValueListenableBuilder<Cosmetics>(
                    valueListenable: cosmetics,
                    builder: (c, mine, _) => _tab == 0 ? _frames(mine) : _titles(mine),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _frames(Cosmetics mine) {
    return GridView.count(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      crossAxisCount: widget.columns,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: .82,
      children: [
        for (final f in kFrames)
          _Card(
            preview: FramePreview(frame: f, size: 92),
            name: t(f.name),
            price: f.price,
            owned: mine.owns(f.id),
            on: mine.frame == f.id,
            onBuy: () {
              if (buyFrame(f)) {
                equipFrame(f.id);
              } else {
                _short(t('الكوينز مش كفاية'));
              }
            },
            onEquip: () => equipFrame(f.id),
          ),
      ],
    );
  }

  Widget _titles(Cosmetics mine) {
    return GridView.count(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      crossAxisCount: widget.columns,
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: .82,
      children: [
        for (final t0 in kTitles)
          _Card(
            preview: Container(
              height: 92,
              alignment: Alignment.center,
              child: TitleBadge(title: t0, fontSize: 15),
            ),
            name: t(t0.word),
            price: t0.price,
            owned: mine.owns(t0.id),
            on: mine.title == t0.id,
            onBuy: () {
              if (buyTitle(t0)) {
                equipTitle(t0.id);
              } else {
                _short(t('الكوينز مش كفاية'));
              }
            },
            onEquip: () => equipTitle(t0.id),
          ),
      ],
    );
  }

  void _short(String s) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: on ? kShopGold.withValues(alpha: .92) : kShopCream.withValues(alpha: .08),
          border: Border.all(color: on ? Colors.transparent : kShopGold.withValues(alpha: .40)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: on ? kShopInk : kShopCream,
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.preview,
    required this.name,
    required this.price,
    required this.owned,
    required this.on,
    required this.onBuy,
    required this.onEquip,
  });

  final Widget preview;
  final String name;
  final int price;
  final bool owned;
  final bool on;
  final VoidCallback onBuy;
  final VoidCallback onEquip;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: kShopCream,
        border: Border.all(
          color: on ? kShopGold : kShopGold.withValues(alpha: .55),
          width: on ? 2 : 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .25),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 14),
          preview,
          const SizedBox(height: 10),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: kShopInk,
            ),
          ),
          const Spacer(),
          if (!owned) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CoinPrice(coins: price, height: 22),
              ],
            ),
            const SizedBox(height: 8),
            _Action(label: t('شراء'), filled: true, onTap: onBuy),
          ] else
            _Action(label: on ? t('مُلبَس') : t('ألبس'), filled: !on, onTap: on ? () {} : onEquip),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.label, required this.filled, required this.onTap});
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12),
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: filled ? kShopGold : kShopInk.withValues(alpha: .06),
          border: Border.all(color: filled ? Colors.transparent : kShopInk.withValues(alpha: .18)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: filled ? kShopInk : kShopInk.withValues(alpha: .75),
          ),
        ),
      ),
    );
  }
}
