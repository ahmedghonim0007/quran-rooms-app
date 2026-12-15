import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import 'duel.dart';
import 'duel_net.dart';
import 'i18n.dart';
import 'main.dart' show userPhotoWidget, userName;
import 'profile_link.dart' show kProfileBase, publicProfileId;
import 'quiz_page.dart' show kQuizCream;
import 'quiz_data.dart' show QuizCategory, QuizQuestion;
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
          const SizedBox(height: 10),
          _Choice(
            icon: Icons.keyboard_rounded,
            title: t('عندك كود؟'),
            line: t('اكتب كود صاحبك وتدخل معاه'),
            onTap: () => Navigator.pop(c2, 'join'),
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
  @override
  Widget build(BuildContext context) =>
      _WaitingRoom(code: widget.code, category: widget.category.name);
}

/// The room, while it waits for the friend. One place, used by the room page
/// and by the live duel screen, so the code, the link and the countdown can
/// never drift apart.
class _WaitingRoom extends StatefulWidget {
  const _WaitingRoom({required this.code, required this.category, this.note});
  final String code;
  final String category;
  final String? note;

  @override
  State<_WaitingRoom> createState() => _WaitingRoomState();
}

class _WaitingRoomState extends State<_WaitingRoom> {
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
      ShareParams(text: '${t('تحدي في سكون')} — ${t(widget.category)}\n$_link'),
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
                widget.note ??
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

/// The duel itself: one shared timeline, two phones, nobody waiting.
///
/// The question on screen is decided by the clock, not by either player:
/// question n is up from startAt + n*10s to startAt + (n+1)*10s on both
/// phones. Answering early only records the answer, and the last slot ends
/// the round.
class DuelRoundPage extends StatefulWidget {
  const DuelRoundPage({
    super.key,
    required this.categoryName,
    required this.questions,
    required this.startAt,
    this.myName = '',
    this.myScore = 0,
    this.rivalName = '',
    this.rivalPhoto = '',
    this.rivalScore = 0,
    this.onAnswer,
  });

  final String categoryName;
  final List<QuizQuestion> questions;
  final DateTime startAt;
  final String myName;
  final int myScore;
  final String rivalName;
  final String rivalPhoto;
  final int rivalScore;

  /// Told to the room: the object grades it and sends both scores back, so
  /// nothing on this screen decides a score.
  final void Function(int index, int choice)? onAnswer;

  @override
  State<DuelRoundPage> createState() => _DuelRoundPageState();
}

class _DuelRoundPageState extends State<DuelRoundPage> {
  Timer? _tick;
  int _index = -1;
  int _slotLeft = kDuelSeconds;
  int _picked = -1;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 200), (_) => _step());
    _step();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _step() {
    if (!mounted || _done) return;
    final ms = DateTime.now().difference(widget.startAt).inMilliseconds;
    final i = ms < 0 ? 0 : ms ~/ (kDuelSeconds * 1000);
    if (i >= widget.questions.length) {
      // The clock is the only thing that ends it. The room sends the result;
      // this screen just stops asking.
      _done = true;
      _tick?.cancel();
      return;
    }
    final left = kDuelSeconds - ((ms % (kDuelSeconds * 1000)) ~/ 1000);
    if (i != _index) {
      setState(() {
        _index = i;
        _slotLeft = left;
        _picked = -1;
      });
    } else if (left != _slotLeft) {
      setState(() => _slotLeft = left);
    }
  }

  void _answer(int choice) {
    if (_picked != -1) return;
    setState(() => _picked = choice);
    widget.onAnswer?.call(_index, choice);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    if (_index < 0)
      return Scaffold(backgroundColor: p.bg, body: const SizedBox());
    final q = widget.questions[_index];
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Row(
                children: [
                  _Score(
                    name: widget.myName.isEmpty
                        ? (userName.isEmpty ? t('انت') : userName)
                        : widget.myName,
                    score: widget.myScore,
                    mine: true,
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        t('تحدي صاحبك'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: gold,
                        ),
                      ),
                    ),
                  ),
                  _Score(
                    name: widget.rivalName.isEmpty
                        ? t('صاحبك')
                        : widget.rivalName,
                    score: widget.rivalScore,
                    photo: widget.rivalPhoto,
                    mine: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _slotLeft / kDuelSeconds,
                        minHeight: 5,
                        backgroundColor: gold.withValues(alpha: .14),
                        valueColor: AlwaysStoppedAnimation<Color>(
                          _slotLeft <= 3 ? const Color(0xFFE86A5F) : gold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    arDigits(_slotLeft),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: _slotLeft <= 3 ? const Color(0xFFE86A5F) : gold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        color: kQuizCream,
                      ),
                      child: Text(
                        q.q,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 17,
                          height: 1.8,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF241A08),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    for (var i = 0; i < q.answers.length; i++) ...[
                      _DuelAnswer(
                        text: q.answers[i],
                        picked: _picked == i,
                        right: _picked != -1 && i == q.right,
                        wrong: _picked == i && i != q.right,
                        onTap: () => _answer(i),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Score extends StatelessWidget {
  const _Score({
    required this.name,
    required this.score,
    required this.mine,
    this.photo = '',
  });
  final String name;
  final int score;
  final bool mine;
  final String photo;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        duelAvatar(context, name: name, photo: photo, size: 30, mine: mine),
        const SizedBox(width: 7),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: p.text,
              ),
            ),
            // The number and the word together: a bare ٠ in Cairo is a dot,
            // and on its own it reads as a broken glyph, not as zero.
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  arDigits(score),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    color: gold,
                  ),
                ),
                const SizedBox(width: 3),
                Text(
                  t('نقطة'),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: p.text.withValues(alpha: .5),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _DuelAnswer extends StatelessWidget {
  const _DuelAnswer({
    required this.text,
    required this.picked,
    required this.right,
    required this.wrong,
    required this.onTap,
  });
  final String text;
  final bool picked;
  final bool right;
  final bool wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final fill = right
        ? const Color(0xFF1F6B4A)
        : wrong
        ? const Color(0xFF7A2A26)
        : gold.withValues(alpha: .06);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: fill,
          border: Border.all(
            color: right || wrong
                ? fill
                : gold.withValues(alpha: picked ? .9 : .28),
          ),
        ),
        child: Text(
          text,
          textAlign: TextAlign.right,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: right || wrong ? Colors.white : p.text,
          ),
        ),
      ),
    );
  }
}

/// A player's circle: his photo, or the first letter of his name in gold.
Widget duelAvatar(
  BuildContext context, {
  required String name,
  String photo = '',
  double size = 48,
  bool mine = false,
}) {
  final p = context.p;
  final gold = p.gold?.first ?? const Color(0xFFD9C08A);
  if (mine) {
    final w = userPhotoWidget(size);
    if (w != null) {
      return SizedBox(
        width: size,
        height: size,
        child: ClipOval(child: SizedBox.expand(child: w)),
      );
    }
  }
  if (photo.isNotEmpty) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(
        child: Image.network(
          photo,
          fit: BoxFit.cover,
          errorBuilder: (c, e, s) => _letter(name, size, gold, p),
        ),
      ),
    );
  }
  return _letter(name, size, gold, p);
}

Widget _letter(String name, double size, Color gold, Pal p) => Container(
  width: size,
  height: size,
  alignment: Alignment.center,
  decoration: BoxDecoration(
    shape: BoxShape.circle,
    color: gold.withValues(alpha: .14),
    border: Border.all(color: gold.withValues(alpha: .55)),
  ),
  child: Text(
    name.isEmpty ? '؟' : name.characters.first,
    style: TextStyle(
      fontSize: size * .42,
      fontWeight: FontWeight.w900,
      color: gold,
    ),
  ),
);

/// Who won, with both names and both pictures.
class DuelResultPage extends StatelessWidget {
  const DuelResultPage({
    super.key,
    required this.categoryName,
    required this.mine,
    required this.theirs,
    this.rivalName = '',
    this.rivalPhoto = '',
  });
  final String categoryName;
  final int mine;
  final int theirs;
  final String rivalName;
  final String rivalPhoto;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final won = mine > theirs;
    final tie = mine == theirs;
    final head = tie ? t('تعادل') : (won ? t('كسبت') : t('خسرت'));
    final tone = tie
        ? gold
        : (won ? const Color(0xFF6FD3A2) : const Color(0xFFE86A5F));
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Text(
                head,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w900,
                  color: tone,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                categoryName,
                style: TextStyle(
                  fontSize: 12.5,
                  color: p.text.withValues(alpha: .55),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: _Card(
                      name: userName.isEmpty ? t('انت') : userName,
                      score: mine,
                      mine: true,
                      winner: won,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      t('ضد'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.text.withValues(alpha: .45),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _Card(
                      name: rivalName.isEmpty ? t('صاحبك') : rivalName,
                      score: theirs,
                      photo: rivalPhoto,
                      mine: false,
                      winner: !won && !tie,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [const Color(0xFFF3DCA4), gold],
                      ),
                    ),
                    child: Text(
                      t('تمام'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF2A1B00),
                      ),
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

class _Card extends StatelessWidget {
  const _Card({
    required this.name,
    required this.score,
    required this.mine,
    required this.winner,
    this.photo = '',
  });
  final String name;
  final int score;
  final bool mine;
  final bool winner;
  final String photo;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: gold.withValues(alpha: winner ? .12 : .05),
        border: Border.all(color: gold.withValues(alpha: winner ? .75 : .22)),
      ),
      child: Column(
        children: [
          duelAvatar(context, name: name, photo: photo, size: 62, mine: mine),
          const SizedBox(height: 10),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: p.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            arDigits(score),
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              color: gold,
            ),
          ),
        ],
      ),
    );
  }
}

/// The live duel: it makes the room (or sits down in one), waits for the
/// friend, plays the round off the room's own clock, and shows the result the
/// room sends. Everything that matters — the questions, the start time, both
/// scores — comes from the room, never from this phone.
class DuelPlayPage extends StatefulWidget {
  const DuelPlayPage({
    super.key,
    required this.categoryName,
    this.questions,
    this.joinCode,
  });

  final String categoryName;

  /// The host brings the ten questions; a guest gets them from the room.
  final List<QuizQuestion>? questions;

  /// Set when this phone is the one joining.
  final String? joinCode;

  @override
  State<DuelPlayPage> createState() => _DuelPlayPageState();
}

class _DuelPlayPageState extends State<DuelPlayPage> {
  DuelNet? _net;
  StreamSubscription<Map<String, dynamic>>? _sub;
  String _code = '';
  String _cat = '';
  String _why = '';
  String _phase = 'connecting';
  DateTime? _startAt;
  List<QuizQuestion> _qs = const <QuizQuestion>[];
  String _rivalName = '';
  String _rivalPhoto = '';
  int _mine = 0;
  int _theirs = 0;
  bool _isGuest = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _net?.close();
    super.dispose();
  }

  Future<void> _connect() async {
    try {
      final name = userName.isEmpty ? 'لاعب' : userName;
      var photo = '';
      try {
        photo = '$kProfileBase/a/${await publicProfileId()}';
      } catch (_) {}
      final guest = widget.joinCode != null;
      final code = guest
          ? widget.joinCode!
          : await DuelNet.create(
              category: _cat,
              questions: widget.questions ?? const <QuizQuestion>[],
              name: name,
              photo: photo,
            );
      final net = await DuelNet.join(
        code: code,
        role: guest ? 'guest' : 'host',
        name: name,
        photo: photo,
      );
      if (!mounted) {
        await net.close();
        return;
      }
      _net = net;
      _isGuest = guest;
      _sub = net.events.stream.listen(_onEvent);
      setState(() {
        _code = code;
        _cat = widget.categoryName;
        _phase = 'waiting';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _why = '$e';
        _phase = 'lost';
      });
    }
  }

  void _onEvent(Map<String, dynamic> m) {
    if (!mounted) return;
    switch (m['t']) {
      case 'hello':
        setState(() {
          _code = (m['code'] as String?) ?? _code;
          final cat = (m['cat'] as String?) ?? '';
          if (cat.isNotEmpty) _cat = cat;
          final qs = m['qs'];
          if (qs is List && _qs.isEmpty) {
            _qs = <QuizQuestion>[
              for (final q in qs)
                QuizQuestion('${q['q']}', <String>[
                  for (final a in (q['answers'] as List)) '$a',
                ], (q['right'] as num).toInt()),
            ];
          }
          final h = m['host'];
          final g = m['guest'];
          final other = _isGuest ? h : g;
          if (other is Map) {
            _rivalName = '${other['name'] ?? ''}';
            _rivalPhoto = '${other['photo'] ?? ''}';
          }
        });
        break;
      case 'start':
        final at = (m['at'] as num?)?.toInt() ?? 0;
        if (at <= 0) return;
        setState(() {
          _startAt = DateTime.fromMillisecondsSinceEpoch(at);
          _phase = 'playing';
        });
        break;
      case 'score':
        setState(() {
          final h = (m['host'] as num?)?.toInt() ?? 0;
          final g = (m['guest'] as num?)?.toInt() ?? 0;
          _mine = _isGuest ? g : h;
          _theirs = _isGuest ? h : g;
        });
        break;
      case 'end':
        final h = m['host'];
        final g = m['guest'];
        final hs = h is Map ? ((h['score'] as num?)?.toInt() ?? 0) : 0;
        final gs = g is Map ? ((g['score'] as num?)?.toInt() ?? 0) : 0;
        setState(() {
          _mine = _isGuest ? gs : hs;
          _theirs = _isGuest ? hs : gs;
          final other = _isGuest ? h : g;
          if (other is Map) {
            _rivalName = '${other['name'] ?? _rivalName}';
            _rivalPhoto = '${other['photo'] ?? _rivalPhoto}';
          }
          _phase = 'ended';
        });
        break;
      case 'closed':
        setState(() => _phase = 'closed');
        break;
      case 'gone':
        if (_phase != 'ended') setState(() => _phase = 'lost');
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    switch (_phase) {
      case 'playing':
        return DuelRoundPage(
          categoryName: _cat,
          questions: _qs,
          startAt: _startAt!,
          myScore: _mine,
          rivalName: _rivalName,
          rivalPhoto: _rivalPhoto,
          rivalScore: _theirs,
          onAnswer: (i, c) => _net?.answer(i, c),
        );
      case 'ended':
        return DuelResultPage(
          categoryName: _cat,
          mine: _mine,
          theirs: _theirs,
          rivalName: _rivalName,
          rivalPhoto: _rivalPhoto,
        );
      case 'waiting':
        return _WaitingRoom(
          code: _code,
          category: _cat,
          note: t('مستنيين صاحبك يدخل، أول ما يدخل تبدأ الجولة على طول'),
        );
      case 'closed':
      case 'lost':
        return _Trouble(closed: _phase == 'closed', why: _why);
      default:
        return Scaffold(
          backgroundColor: p.bg,
          body: const Center(child: CircularProgressIndicator()),
        );
    }
  }
}

class _Trouble extends StatelessWidget {
  const _Trouble({required this.closed, this.why = ''});
  final bool closed;

  /// What actually went wrong, small, so a screenshot of this screen is enough
  /// to know why instead of guessing.
  final String why;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  closed ? Icons.timer_off_rounded : Icons.wifi_off_rounded,
                  size: 40,
                  color: gold,
                ),
                const SizedBox(height: 14),
                Text(
                  closed
                      ? t('الغرفة اتقفلت، اعمل تحدي جديد')
                      : t('مقدرناش نوصل للغرفة'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, height: 1.6, color: p.text),
                ),
                if (why.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    why,
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.4,
                      color: p.text.withValues(alpha: .4),
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                _Btn(
                  icon: Icons.arrow_forward_rounded,
                  label: t('رجوع'),
                  gold: true,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The box for a code someone read out loud.
Future<String?> askForDuelCode(BuildContext context) async {
  final p = context.p;
  final gold = p.gold?.first ?? const Color(0xFFD9C08A);
  final c = TextEditingController();
  final code = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      backgroundColor: p.bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: gold.withValues(alpha: .35)),
      ),
      title: Text(
        t('اكتب الكود'),
        style: TextStyle(color: p.text, fontSize: 16),
      ),
      content: TextField(
        controller: c,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 22,
          letterSpacing: 6,
          fontWeight: FontWeight.w900,
          color: gold,
        ),
        maxLength: 6,
        decoration: InputDecoration(counterText: '', hintText: '------'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(d),
          child: Text(t('إلغاء'), style: TextStyle(color: p.dim)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(d, cleanDuelCode(c.text)),
          child: Text(
            t('دخول'),
            style: TextStyle(color: gold, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
  );
  c.dispose();
  if (code == null || !isDuelCode(code)) return null;
  return code;
}
