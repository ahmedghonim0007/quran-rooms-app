import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'frame_art.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop, IconBox;
import 'theme.dart';

/// One section of the store. The bar at the top lists them; the first is
/// selected when the page opens.
class StoreSection {
  const StoreSection(this.id, this.title);
  final String id;
  final String title;
}

/// The store the coins are spent in. For now the shell only: the section bar,
/// the coin counter on the left, and the showcase area for the first section,
/// the profile-picture frames. Nothing here can be bought yet.
class StorePage extends StatefulWidget {
  const StorePage({super.key, this.columns = 3});

  /// Cards per row. Three on a phone; the tests render other widths.
  final int columns;

  @override
  State<StorePage> createState() => _StorePageState();
}

class _StorePageState extends State<StorePage> {
  late final List<StoreSection> _sections = [StoreSection('frames', t('الأطارات'))];
  int _at = 0;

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

  late final List<FrameSpec> _frames = buildFrames();

  Widget _body(Pal p) {
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: widget.columns,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: widget.columns == 3 ? .60 : widget.columns == 4 ? .50 : .42,
      ),
      itemCount: _frames.length,
      itemBuilder: (c, i) => _FrameCard(spec: _frames[i], number: i + 1),
    );
  }
}

class _FrameCard extends StatelessWidget {
  const _FrameCard({required this.spec, required this.number});
  final FrameSpec spec;
  final int number;

  static String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line(.14)),
        gradient: LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: sectionGround(p)),
      ),
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      child: Column(children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.tint(.12),
              border: Border.all(color: p.accent.withValues(alpha: .55)),
            ),
            child: Text(_ar(number), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.accent, height: 1.1)),
          ),
        ),
        Expanded(child: LayoutBuilder(builder: (c, k) => Center(child: Transform.scale(scale: 1.3, child: FrameArt(spec: spec, size: k.maxWidth.clamp(60.0, 120.0)))))),
        Text(spec.name,
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.35, color: p.text)),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 14,
            height: 14,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [kCoinGoldLight, kCoinGoldMid]),
            ),
          ),
          const SizedBox(width: 5),
          Text('${_ar(spec.price)} ${t('كوينز')}', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.text2)),
        ]),
        const SizedBox(height: 7),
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
    );
  }
}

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
