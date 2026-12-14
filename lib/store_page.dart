import 'package:flutter/material.dart';

import 'coins_pill.dart';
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
  const StorePage({super.key});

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

  Widget _body(Pal p) {
    // The frames arrive with the next step; until then the showcase says so.
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.line(.14)),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: sectionGround(p),
          ),
        ),
        alignment: Alignment.center,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.storefront_rounded, size: 40, color: p.accent),
          const SizedBox(height: 12),
          Text(t('الأطارات جاية قريب'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
        ]),
      ),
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
