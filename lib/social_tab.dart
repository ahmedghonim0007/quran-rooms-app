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
  int _half = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: Row(
            children: [
              _seg(p, 0, 'الناس', Icons.people_alt_outlined),
              const SizedBox(width: 8),
              _seg(p, 1, 'المنشورات', Icons.article_outlined),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _half,
            children: const [
              ChatPeoplePage(chrome: false),
              PostsPage(live: true),
            ],
          ),
        ),
      ],
    );
  }

  Widget _seg(Pal p, int i, String label, IconData icon) {
    final gold = p.gold?.first ?? p.accent;
    final on = _half == i;
    return GestureDetector(
      onTap: () => setState(() => _half = i),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: on ? gold.withValues(alpha: .16) : Colors.transparent,
          border: Border.all(
            color: on ? gold.withValues(alpha: .55) : p.line(.10),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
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
    );
  }
}
