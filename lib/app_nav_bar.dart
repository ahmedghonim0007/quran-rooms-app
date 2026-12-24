import 'package:flutter/material.dart';

import 'i18n.dart';
import 'theme.dart';

/// The app's bottom navigation. Kept deliberately short so it takes as little
/// as possible from the page, and drawn over the page at 92% with a hairline
/// along its top edge, so it reads as a light strip rather than a solid block.
/// Every item keeps a 48 dp touch target.
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.p,
    required this.tab,
    required this.onTap,
    required this.onAdd,
  });

  final Pal p;
  final int tab;
  final ValueChanged<int> onTap;

  /// The + in the middle: the one control on this bar that adds instead of
  /// opening a section.
  final VoidCallback onAdd;

  static const double barHeight = kAppNavBarHeight;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: p.bg.withValues(alpha: .92),
      border: Border(top: BorderSide(color: p.line(.10))),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: barHeight,
        child: Row(
          children: [
            _item(Icons.home_rounded, 'الرئيسية', 0),
            _item(Icons.menu_book_rounded, 'القرآن', 1),
            // الوسط بقى زر الإضافة: دايرة أكبر شوية من الأيقونات حواليه عشان
            // العين تقع عليها، ومش ضخمة عشان تفضل جزء من الشريط. الدردشات
            // نفسها لسه في التطبيق، بس مابقاش ليها أيقونة هنا.
            _add(),
            _item(Icons.play_circle_outline_rounded, 'ريلز', 3),
            _item(Icons.person_rounded, 'حسابي', 4),
          ],
        ),
      ),
    ),
  );

  /// زر الإضافة اللي في نص الشريط.
  Widget _add() => Expanded(
    child: InkWell(
      onTap: onAdd,
      borderRadius: BorderRadius.circular(30),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Center(
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.accent,
              boxShadow: p.dark
                  ? [
                      BoxShadow(
                        color: p.accent.withValues(alpha: .30),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: Icon(Icons.add_rounded, size: 24, color: p.onAccent),
          ),
        ),
      ),
    ),
  );

  Widget _item(IconData icon, String label, int i, {bool big = false}) =>
      Expanded(
        child: InkWell(
          onTap: () => onTap(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: big ? 25 : 20,
                  color: i == tab ? p.icon : p.dim,
                ),
                const SizedBox(height: 2),
                Text(
                  t(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.0,
                    color: i == tab ? p.icon : p.dim,
                    fontWeight: i == tab ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}
