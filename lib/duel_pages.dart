import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'duel.dart';
import 'i18n.dart';
import 'quiz_data.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// How a category is played: alone, or against a friend.
Future<String?> showPlayChoice(BuildContext context, QuizCategory c) {
  final p = context.p;
  final gold = p.gold?.first ?? const Color(0xFFD9C08A);
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (c2) => Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: p.bg,
        border: Border.all(color: gold.withValues(alpha: .35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              color: gold.withValues(alpha: .35),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t(c.name),
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: p.text,
            ),
          ),
          const SizedBox(height: 12),
          _Choice(
            icon: Icons.person_rounded,
            title: t('فردي'),
            line: t('تلعب لوحدك، زي ما انت متعوّد'),
            onTap: () => Navigator.pop(c2, 'solo'),
          ),
          const SizedBox(height: 10),
          _Choice(
            icon: Icons.people_alt_rounded,
            title: t('تحدي صاحبك'),
            line: t('انت وصاحبك على نفس الأسئلة في نفس الوقت'),
            gold: true,
            onTap: () => Navigator.pop(c2, 'duel'),
          ),
        ],
      ),
    ),
  );
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.line,
    required this.onTap,
    this.gold = false,
  });
  final IconData icon;
  final String title;
  final String line;
  final VoidCallback onTap;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final g = p.gold?.first ?? const Color(0xFFD9C08A);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: gold
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [const Color(0xFFF3DCA4), g],
                )
              : null,
          color: gold ? null : g.withValues(alpha: .06),
          border: Border.all(color: g.withValues(alpha: gold ? .9 : .28)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: gold ? const Color(0xFF2A1B00) : g),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: gold ? const Color(0xFF2A1B00) : p.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    line,
                    style: TextStyle(
                      fontSize: 11.5,
                      height: 1.3,
                      color: gold
                          ? const Color(0xFF2A1B00).withValues(alpha: .72)
                          : p.text.withValues(alpha: .6),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              size: 18,
              color: gold ? const Color(0xFF2A1B00) : p.dim,
            ),
          ],
        ),
      ),
    );
  }
}

/// The room, while it waits for the friend: the code, the link, and how long
/// it stays open. The room itself lives in a Durable Object; this screen is
/// what the host sees until the other phone knocks.
class DuelRoomPage extends StatefulWidget {
  const DuelRoomPage({super.key, required this.category, required this.code});
  final QuizCategory category;
  final String code;

  @override
  State<DuelRoomPage> createState() => _DuelRoomPageState();
}

class _DuelRoomPageState extends State<DuelRoomPage> {
  late int _left = kDuelWaitSeconds;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  String get _link => duelLink(widget.code);

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t('اللينك اتنسخ'))));
  }

  Future<void> _share() async {
    await SharePlus.instance.share(
      ShareParams(
        text: '${t('تحدي في سكون')} — ${t(widget.category.name)}\n$_link',
      ),
    );
  }

  String get _clock {
    final m = (_left ~/ 60).toString().padLeft(2, '0');
    final s = (_left % 60).toString().padLeft(2, '0');
    return arDigits(int.parse('$m$s'))
        .replaceAllMapped(RegExp(r'^(..)'), (mm) => '${mm[1]}:');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final closed = _left <= 0;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
          child: Column(
            children: [
              Row(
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
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 19,
                        color: gold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      t('تحدي صاحبك'),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: p.text,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                t('الكود'),
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.text.withValues(alpha: .55),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: gold.withValues(alpha: .08),
                  border: Border.all(color: gold.withValues(alpha: .45)),
                ),
                child: Text(
                  widget.code.split('').join(' '),
                  style: TextStyle(
                    fontSize: 30,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w900,
                    color: gold,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                t('ابعت الكود أو اللينك لصاحبك، وأول ما يدخل تبدأ الجولة'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: p.text.withValues(alpha: .6),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _Btn(
                      icon: Icons.copy_rounded,
                      label: t('انسخ اللينك'),
                      onTap: _copy,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Btn(
                      icon: Icons.share_rounded,
                      label: t('شارك'),
                      gold: true,
                      onTap: _share,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                closed
                    ? t('الغرفة اتقفلت')
                    : '${t('الغرفة هتقفل بعد')} $_clock',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: closed
                      ? const Color(0xFFE86A5F)
                      : p.text.withValues(alpha: .55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  const _Btn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.gold = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final g = p.gold?.first ?? const Color(0xFFD9C08A);
    final fg = gold ? const Color(0xFF2A1B00) : p.text;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: gold
              ? LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [const Color(0xFFF3DCA4), g],
                )
              : null,
          color: gold ? null : g.withValues(alpha: .08),
          border: Border.all(color: g.withValues(alpha: gold ? .9 : .30)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: fg),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
