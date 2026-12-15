import 'package:flutter/material.dart';

import 'chat_page.dart';
import 'i18n.dart';
import 'posts_page.dart';
import 'theme.dart';

/// The social half of the app, under the tab in the middle of the bar.
///
/// Two halves, one switch: الناس is everyone registered, المنشورات is the wall.
/// A switch rather than a sixth tab, because the bar already carries five and a
/// small phone has no room for another.
class SocialTab extends StatefulWidget {
  const SocialTab({super.key});

  @override
  State<SocialTab> createState() => _SocialTabState();
}

class _SocialTabState extends State<SocialTab> {
  int _half_ = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Column(
      children: [
        _switch(p),
        Expanded(
          child: IndexedStack(
            index: _half_,
            children: const [
              ChatPeoplePage(chrome: false),
              PostsPage(live: true),
            ],
          ),
        ),
      ],
    );
  }

  /// The two halves, stuck together as one control that fills the width: a
  /// single box with a divider down the middle, the chosen half lit.
  Widget _switch(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: p.surface,
        border: Border.all(color: p.line(.14)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          _half(p, gold, 0, 'الناس', Icons.people_alt_outlined),
          Container(width: 1, height: 34, color: p.line(.14)),
          _half(p, gold, 1, 'المنشورات', Icons.article_outlined),
        ],
      ),
    );
  }

  Widget _half(Pal p, Color gold, int i, String label, IconData icon) {
    final on = _half_ == i;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _half_ = i),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          color: on ? gold.withValues(alpha: .14) : Colors.transparent,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: on ? gold : p.dim),
              const SizedBox(width: 6),
              Text(
                t(label),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: on ? FontWeight.w900 : FontWeight.w700,
                  color: on ? p.text : p.dim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
