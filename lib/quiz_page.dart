import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'helps.dart';
import 'i18n.dart';
import 'main.dart' show IconBox;
import 'quran_text.dart' show arDigits;
import 'quiz_data.dart';
import 'theme.dart';
import 'ui_sound.dart';

const Color kQuizRight = Color(0xFF3FBF7F);
const Color kQuizWrong = Color(0xFFE0554F);

/// The quiz screens have a ground of their own: the same emerald as the
/// challenges, lifted and warmed so the gold medallions and the cream cards sit
/// on it instead of sinking into black.
const Color kQuizTop = Color(0xFF1E5044);
const Color kQuizMid = Color(0xFF17403A);
const Color kQuizFoot = Color(0xFF122F2B);
const Color kQuizCream = Color(0xFFFBF4E4);
const Color kQuizInk = Color(0xFF2B1D08);
const Color kQuizGold = Color(0xFFE0C48C);

/// The ground under a quiz screen: the emerald, a warm gold light at the top,
/// and the vignette that keeps the edges down.
class _QuizGround extends StatelessWidget {
  const _QuizGround({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [kQuizTop, kQuizMid, kQuizFoot],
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
                colors: [
                  kQuizGold.withValues(alpha: .16),
                  kQuizGold.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: .95,
                colors: [
                  Colors.black.withValues(alpha: 0),
                  Colors.black.withValues(alpha: .34),
                ],
                stops: const [.55, 1],
              ),
            ),
          ),
        ),
        Positioned.fill(child: child),
      ],
    );
  }
}

/// One round: a question at a time, four answers, ten seconds each.
///
/// The round has no length. Questions come from the bank in a fresh random
/// order, and when the bank runs out it is shuffled again and they keep coming;
/// the round ends when he closes it himself.
///
/// The clock is per question, not per round: answer and the next question comes
/// with a fresh twenty. The twenty running out ends the round on the spot and
/// the result comes up — the clock is the end, not a skipped question.
class QuizRoundPage extends StatefulWidget {
  const QuizRoundPage({
    super.key,
    required this.category,
    required this.bank,
    this.seconds = kQuestionSeconds,
    this.random,
  });

  final QuizCategory category;
  final List<QuizQuestion> bank;
  final int seconds;
  final math.Random? random;

  @override
  State<QuizRoundPage> createState() => _QuizRoundPageState();
}

class _QuizRoundPageState extends State<QuizRoundPage> {
  late final math.Random _rng = widget.random ?? math.Random();
  late List<QuizQuestion> _queue = <QuizQuestion>[];
  late QuizQuestion _q;
  QuizQuestion? _last;
  int _left = 0;
  int _picked = -1;
  bool _shown = false;
  bool _over = false;
  int _right = 0;
  int _wrong = 0;
  int _missed = 0;

  /// The helps at work in this round: the seconds left of the doubled-points
  /// window, and the answers 50:50 took off the board.
  int _doubleLeft = 0;
  final Set<int> _gone = <int>{};
  Timer? _clock;
  Timer? _doubleClock;

  @override
  void initState() {
    super.initState();
    _q = _deal();
    _start();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _doubleClock?.cancel();
    super.dispose();
  }

  /// The next question. The bank is shuffled and dealt from, and when it runs
  /// out it is shuffled again, so the questions never stop and never repeat
  /// back to back.
  QuizQuestion _deal() {
    if (_queue.isEmpty) {
      final batch = List<QuizQuestion>.of(widget.bank)..shuffle(_rng);
      if (batch.length > 1 && batch.first.q == _last?.q) {
        batch.add(batch.removeAt(0));
      }
      _queue = batch;
    }
    final next = _queue.removeAt(0).shuffled(_rng);
    _last = next;
    return next;
  }

  void _next() {
    setState(() {
      _q = _deal();
      _gone.clear();
      _start();
    });
  }

  void _start() {
    _left = widget.seconds;
    _picked = -1;
    _shown = false;
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _shown) return;
      setState(() => _left--);
      if (_left <= 5 && _left > 0) UiSound.i.tick();
      if (_left <= 0) _timeUp();
    });
  }

  void _timeUp() {
    _clock?.cancel();
    if (!mounted) return;
    setState(() {
      _shown = true;
      _missed++;
      _over = true;
    });
    // The twenty ran out: the round is over, and the result comes up.
    _finish();
  }

  void _answer(int i) {
    if (_shown || _over) return;
    _clock?.cancel();
    final q = _q;
    final ok = i == q.right;
    setState(() {
      _picked = i;
      _shown = true;
      if (ok) {
        _right++;
      } else {
        _wrong++;
      }
    });
    if (ok) {
      UiSound.i.complete();
      addQuizScore(_doubleLeft > 0 ? kPointsPerRight * 2 : kPointsPerRight);
      coinBalance.value += kCoinsPerRight;
    } else {
      UiSound.i.tick();
    }
    Future.delayed(const Duration(milliseconds: 850), () {
      if (!mounted) return;
      _next();
    });
  }

  /// Uses one of the helps he owns, here in the round. Each is spent as it is
  /// used; the ticket is not a round help, it opens the big competition.
  void _useHelp(String id) {
    if (!spendHelp(id)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t('مش معاك من ده'))));
      return;
    }
    switch (id) {
      case 'double':
        // Sixty seconds of doubled points, running across questions: the
        // window belongs to the round, not to the question on screen.
        _doubleClock?.cancel();
        setState(() => _doubleLeft = kDoubleSeconds);
        _doubleClock = Timer.periodic(const Duration(seconds: 1), (t) {
          if (!mounted) return;
          setState(() => _doubleLeft--);
          if (_doubleLeft <= 0) t.cancel();
        });
        break;
      case 'time':
        setState(() => _left += 10);
        break;
      case 'fifty':
        final wrong = <int>[
          for (var i = 0; i < _q.answers.length; i++)
            if (i != _q.right) i,
        ]..shuffle(_rng);
        setState(() => _gone.addAll(wrong.take(2)));
        break;
      case 'skip':
        _next();
        break;
    }
  }

  void _finish() {
    if (!mounted) return;
    _clock?.cancel();
    _doubleClock?.cancel();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuizResultPage(
          category: widget.category,
          right: _right,
          wrong: _wrong,
          missed: _missed,
          bank: widget.bank,
          seconds: widget.seconds,
          random: widget.random,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _q;
    return Scaffold(
      backgroundColor: kQuizFoot,
      body: _QuizGround(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    IconBox(icon: Icons.close_rounded, onTap: _finish),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: Text(
                              t(widget.category.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: kQuizCream,
                              ),
                            ),
                          ),
                          if (_doubleLeft > 0) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: kQuizGold.withValues(alpha: .18),
                                border: Border.all(
                                  color: kQuizGold.withValues(alpha: .55),
                                ),
                              ),
                              child: Text(
                                '×٢ ${arDigits(_doubleLeft)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: kQuizGold,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    _Clock(left: _left, of: widget.seconds),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // The four that are used in a round, as small chips with what he
              // holds left of each. The ticket is not here: it opens the big
              // competition, not a round.
              ValueListenableBuilder<Map<String, int>>(
                valueListenable: helps,
                builder: (c, mine, _) => SizedBox(
                  height: 30,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final id in const [
                        'double',
                        'fifty',
                        'time',
                        'skip',
                      ])
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 6),
                          child: HelpChip(
                            help: helpById(id)!,
                            count: mine[id] ?? 0,
                            size: 28,
                            onTap: () => _useHelp(id),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                // Centred in the screen when it fits, and scrolling when a long
                // question needs the room.
                child: LayoutBuilder(
                  builder: (c, box) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(0, box.maxHeight - 22),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _QuestionCard(text: q.q),
                          const SizedBox(height: 14),
                          for (int i = 0; i < q.answers.length; i++) ...[
                            if (_gone.contains(i))
                              const SizedBox.shrink()
                            else
                              _Answer(
                                text: q.answers[i],
                                state: !_shown
                                    ? _AnswerState.idle
                                    : i == q.right
                                    ? _AnswerState.right
                                    : i == _picked
                                    ? _AnswerState.wrong
                                    : _AnswerState.dim,
                                onTap: _shown ? null : () => _answer(i),
                              ),
                            const SizedBox(height: 10),
                          ],
                        ],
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

enum _AnswerState { idle, right, wrong, dim }

class _Answer extends StatelessWidget {
  const _Answer({required this.text, required this.state, this.onTap});
  final String text;
  final _AnswerState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final right = state == _AnswerState.right;
    final wrong = state == _AnswerState.wrong;
    final dim = state == _AnswerState.dim;
    final fill = right
        ? const Color(0xFF2E8B5F)
        : wrong
        ? const Color(0xFFC1453B)
        : kQuizCream.withValues(alpha: .10);
    final edge = right || wrong
        ? Colors.white.withValues(alpha: .55)
        : kQuizGold.withValues(alpha: .45);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Opacity(
        opacity: dim ? .45 : 1,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 17),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: fill,
            border: Border.all(color: edge, width: right || wrong ? 1.6 : 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: right || wrong ? .22 : .12,
                ),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: right || wrong ? Colors.white : kQuizCream,
                  ),
                ),
              ),
              if (right)
                const Icon(
                  Icons.check_circle_rounded,
                  size: 21,
                  color: Colors.white,
                )
              else if (wrong)
                const Icon(Icons.cancel_rounded, size: 21, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: kQuizCream,
        border: Border.all(color: kQuizGold.withValues(alpha: .75), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              height: 1.8,
              fontWeight: FontWeight.w800,
              color: kQuizInk,
            ),
          ),
        ],
      ),
    );
  }
}

/// The seconds left, as a ring that empties. Gold while there is time, the
/// wrong-answer red for the last five, so the last five are seen as well as
/// heard.
class _Clock extends StatelessWidget {
  const _Clock({required this.left, required this.of});
  final int left;
  final int of;

  @override
  Widget build(BuildContext context) {
    final late = left <= 5;
    final tone = late ? const Color(0xFFE86A5F) : kQuizGold;
    final v = (left / of).clamp(0.0, 1.0);
    return SizedBox(
      width: 46,
      height: 46,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 46,
            height: 46,
            child: CircularProgressIndicator(
              value: v,
              strokeWidth: 3,
              backgroundColor: kQuizCream.withValues(alpha: .14),
              valueColor: AlwaysStoppedAnimation<Color>(tone),
            ),
          ),
          Text(
            _ar(math.max(left, 0)),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: late ? const Color(0xFFE86A5F) : kQuizCream,
            ),
          ),
        ],
      ),
    );
  }
}

/// What the round came to: the score it added, the coins it earned, and how
/// many he got right, wrong, and let the clock run out on.
class QuizResultPage extends StatelessWidget {
  const QuizResultPage({
    super.key,
    required this.category,
    required this.right,
    required this.wrong,
    required this.missed,
    required this.bank,
    this.seconds = kQuestionSeconds,
    this.random,
  });

  final QuizCategory category;
  final int right;
  final int wrong;
  final int missed;
  final List<QuizQuestion> bank;
  final int seconds;
  final math.Random? random;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kQuizFoot,
      body: _QuizGround(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
            children: [
              Row(
                children: [
                  IconBox(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      t('النتيجة'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: kQuizCream,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  color: kQuizCream,
                  border: Border.all(
                    color: kQuizGold.withValues(alpha: .75),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .28),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      t(category.name),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: kQuizInk.withValues(alpha: .55),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _ar(right * kPointsPerRight),
                      style: const TextStyle(
                        fontSize: 46,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        color: kQuizInk,
                      ),
                    ),
                    Text(
                      t('نقطة'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: kQuizInk.withValues(alpha: .65),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 15,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: kQuizCream.withValues(alpha: .10),
                  border: Border.all(color: kQuizGold.withValues(alpha: .40)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 20,
                      color: kQuizRight,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        t('جاوبت صح'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: kQuizCream,
                        ),
                      ),
                    ),
                    Text(
                      _ar(right),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: kQuizRight,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              // The coins as the app draws them everywhere else, on the ground
              // rather than on the cream, so the one coin stays the same coin.
              Center(
                child: CoinPrice(coins: right * kCoinsPerRight, height: 32),
              ),
              const SizedBox(height: 18),
              _Button(
                label: t('جولة تانية'),
                filled: true,
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QuizRoundPage(
                      category: category,
                      bank: bank,
                      seconds: seconds,
                      random: null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _Button(
                label: t('رجوع'),
                filled: false,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({
    required this.label,
    required this.filled,
    required this.onTap,
  });
  final String label;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: filled ? gold : kQuizCream.withValues(alpha: .08),
          border: Border.all(
            color: filled
                ? Colors.transparent
                : kQuizGold.withValues(alpha: .45),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
            color: filled ? const Color(0xFF2A1B00) : kQuizCream,
          ),
        ),
      ),
    );
  }
}

String _ar(int n) => '$n'.replaceAllMapped(
  RegExp(r'[0-9]'),
  (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
);
