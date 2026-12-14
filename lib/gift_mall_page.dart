import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'gift_art.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop, IconBox;
import 'theme.dart';

/// One section of the mall. The bar at the top lists them; the first is
/// selected when the page opens.
class StoreSection {
  const StoreSection(this.id, this.title);
  final String id;
  final String title;
}

/// The mall the coins are spent in. For now the shape only: the section bar,
/// the coin counter on the left, and the shelf of gifts. Nothing can be sent
/// or bought yet: a gift opens its own card, and the card says the sending
/// arrives with the chat piece.
class GiftMallPage extends StatefulWidget {
  const GiftMallPage({super.key, this.columns = 3});

  /// Cards per row. Three on a phone; the tests render other widths.
  final int columns;

  @override
  State<GiftMallPage> createState() => _GiftMallPageState();
}

class _GiftMallPageState extends State<GiftMallPage> {
  late final List<StoreSection> _sections = [StoreSection('gifts', t('الهدايا'))];
  int _at = 0;
  late final List<GiftSpec> _gifts = buildGifts();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                IconBox(icon: Icons.arrow_forward_rounded, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: goldInk(
                    Text(t('متجر'), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
                    p,
                  ),
                ),
                ValueListenableBuilder<int>(
                  valueListenable: coinBalance,
                  builder: (c, coins, _) => CoinCounterPill(coins: coins, height: 30),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            _SectionBar(sections: _sections, at: _at, onPick: (i) => setState(() => _at = i)),
            const SizedBox(height: 14),
            Expanded(child: _body(p)),
          ]),
        ),
      ),
    );
  }

  Widget _body(Pal p) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: widget.columns,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: widget.columns == 3 ? .52 : widget.columns == 4 ? .45 : .38,
      ),
      itemCount: _gifts.length,
      itemBuilder: (c, i) => _GiftCard(spec: _gifts[i]),
    );
  }
}

class _GiftCard extends StatelessWidget {
  const _GiftCard({required this.spec});
  final GiftSpec spec;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return GestureDetector(
      onTap: () => showGiftSheet(context, spec),
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: p.line(.10)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(p.text.withValues(alpha: .055), p.bg),
              Color.alphaBlend(p.text.withValues(alpha: .015), p.bg),
            ],
          ),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .20), blurRadius: 16, offset: const Offset(0, 7))],
        ),
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
        child: Column(children: [
          Expanded(child: _art(p)),
          const SizedBox(height: 4),
          Text(spec.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, height: 1.3, color: p.text)),
          const SizedBox(height: 7),
          _pricePill(p),
          const SizedBox(height: 8),
          Container(
            height: 28,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kCoinGoldLight, kCoinGold, kCoinGoldMid]),
            ),
            child: Text(t('شراء'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF3A2606), height: 1.1)),
          ),
        ]),
      ),
    );
  }

  /// The gift, as big as the card allows, sitting in a pool of its own light
  /// so it belongs to the card instead of floating on top of it.
  Widget _art(Pal p) {
    return LayoutBuilder(builder: (c, k) {
      final side = math.min(k.maxWidth, k.maxHeight);
      return Stack(alignment: Alignment.center, children: [
        Container(
          width: k.maxWidth * 1.12,
          height: k.maxHeight * 1.12,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [
              p.accent.withValues(alpha: p.dark ? .16 : .12),
              p.accent.withValues(alpha: 0),
            ]),
          ),
        ),
        GiftArt(spec: spec, size: side * .98),
      ]);
    });
  }

  Widget _pricePill(Pal p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 4, 10, 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: p.line(.05),
        border: Border.all(color: p.line(.12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 12,
          height: 12,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kCoinGoldLight, kCoinGoldMid]),
          ),
        ),
        const SizedBox(width: 5),
        Text(arDigits(spec.price), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text2, height: 1.2)),
      ]),
    );
  }
}

/// A gift on its own: the big picture, the name, the price, and the one line
/// that says sending comes with the chat. Nothing here can be sent yet.
Future<void> showGiftSheet(BuildContext context, GiftSpec spec) {
  final p = context.p;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (c) => Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: p.accent.withValues(alpha: .28)),
          gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sectionGround(p)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 44, height: 4, decoration: BoxDecoration(borderRadius: BorderRadius.circular(2), color: p.line(.22))),
          const SizedBox(height: 16),
          GiftArt(spec: spec, size: 190, still: true),
          const SizedBox(height: 12),
          Text(spec.name, textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: p.text)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              color: p.tint(.10),
              border: Border.all(color: kCoinGoldMid.withValues(alpha: .55)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kCoinGoldLight, kCoinGoldMid]),
                ),
              ),
              const SizedBox(width: 7),
              Text('${arDigits(spec.price)} ${t('كوينز')}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: p.text)),
            ]),
          ),
          const SizedBox(height: 18),
          Container(
            height: 46,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [kCoinGoldLight, kCoinGold, kCoinGoldMid]),
            ),
            child: Text(t('شراء'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: Color(0xFF3A2606), height: 1.1)),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: p.line(.05),
              border: Border.all(color: p.line(.10)),
            ),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.chat_bubble_outline_rounded, size: 18, color: p.accent),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t('الشراء لسه مش مفعّل. الهدية هتتشرى بالكوينز، والإرسال هيبقى من المحادثة وتفضل على بروفايل صاحبك.'),
                  style: TextStyle(fontSize: 12.5, height: 1.75, fontWeight: FontWeight.w600, color: p.text2),
                ),
              ),
            ]),
          ),
        ]),
      ),
    ),
  );
}

/// Arabic-Indic digits, the way the app counts everywhere it shows a number.
String arDigits(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

class _SectionBar extends StatelessWidget {
  const _SectionBar({required this.sections, required this.at, required this.onPick});
  final List<StoreSection> sections;
  final int at;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: sections.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (c, i) {
          final on = i == at;
          return InkWell(
            onTap: () => onPick(i),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                color: on ? p.tint(.16) : p.line(.05),
                border: Border.all(color: on ? p.accent.withValues(alpha: .7) : p.line(.1), width: on ? 1.3 : 1),
              ),
              child: Text(sections[i].title,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: on ? p.accent : p.text2)),
            ),
          );
        },
      ),
    );
  }
}
