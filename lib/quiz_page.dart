import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop, IconBox;
import 'quiz_data.dart';
import 'theme.dart';
import 'ui_sound.dart';

const Color kQuizRight = Color(0xFF3FBF7F);
const Color kQuizWrong = Color(0xFFE0554F);

/// One round: a question at a time, four answers, twenty seconds each.
///
/// The clock is per question, not per round. Answer and the next question comes
/// with a fresh twenty; let the twenty run out and the round is over, because
/// the time running out is the end he described, not a skipped question.
class QuizRoundPage extends StatefulWidget {
  const QuizRoundPage({
    super.key,
    required this.category,
    required this.bank,
    this.count = kRoundQuestions,
    this.seconds = kQuestionSeconds,
    this.random,
  });

  final QuizCategory category;
  final List<QuizQuestion> bank;
  final int count;
  final int seconds;
  final math.Random? random;

  @override
  State<QuizRoundPage> createState() => _QuizRoundPageState();
}

class _QuizRoundPageState extends State<QuizRoundPage> {
  late List<QuizQuestion> _round = dealRound(widget.bank, widget.count, random: widget.random);
  int _at = 0;
  int _left = 0;
  int _picked = -1;
  bool _shown = false;
  bool _over = false;
  int _right = 0;
  int _wrong = 0;
  int _missed = 0;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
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
    // A beat on the revealed screen, then the result.
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) _finish();
    });
  }

  void _answer(int i) {
    if (_shown || _over) return;
    _clock?.cancel();
    final q = _round[_at];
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
      addQuizScore(kPointsPerRight);
      coinBalance.value += kCoinsPerRight;
    } else {
      UiSound.i.tick();
    }
    Future.delayed(const Duration(milliseconds: 850), () {
      if (!mounted) return;
      if (_at + 1 >= _round.length) {
        _finish();
      } else {
        setState(() {
          _at++;
          _start();
        });
      }
    });
  }

  void _finish() {
    if (!mounted) return;
    _clock?.cancel();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => QuizResultPage(
          category: widget.category,
          right: _right,
          wrong: _wrong,
          missed: _missed,
          asked: _at + (_shown ? 1 : 0),
          bank: widget.bank,
          count: widget.count,
          seconds: widget.seconds,
          random: widget.random,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final q = _round[_at];
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                IconBox(icon: Icons.close_rounded, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t(widget.category.name),
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
                    Text('${_ar(_at + 1)} ${t('من أصل')} ${_ar(_round.length)}',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.dim)),
                  ]),
                ),
                _Clock(left: _left, of: widget.seconds),
              ]),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 22),
                children: [
                  _QuestionCard(text: q.q, source: _shown ? q.source : null),
                  const SizedBox(height: 14),
                  for (int i = 0; i < q.answers.length; i++) ...[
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
                  if (_over)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(t('خلص الوقت'),
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: kQuizWrong)),
                    ),
                ],
              ),
            ),
          ]),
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
    final p = context.p;
    final tone = state == _AnswerState.right
        ? kQuizRight
        : state == _AnswerState.wrong
            ? kQuizWrong
            : null;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: tone != null
              ? tone.withValues(alpha: .20)
              : Color.alphaBlend(p.text.withValues(alpha: .045), p.bg),
          border: Border.all(
            color: tone ?? p.line(.12),
            width: tone != null ? 2 : 1,
          ),
        ),
        child: Row(children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14.5,
                height: 1.5,
                fontWeight: FontWeight.w700,
                color: state == _AnswerState.dim ? p.dim : p.text,
              ),
            ),
          ),
          if (state == _AnswerState.right)
            const Icon(Icons.check_circle_rounded, size: 20, color: kQuizRight)
          else if (state == _AnswerState.wrong)
            const Icon(Icons.cancel_rounded, size: 20, color: kQuizWrong),
        ]),
      ),
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({required this.text, this.source});
  final String text;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 26),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.line(.10)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(p.text.withValues(alpha: .055), p.bg),
            Color.alphaBlend(p.text.withValues(alpha: .015), p.bg),
          ],
        ),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 16, offset: const Offset(0, 7))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 19, height: 1.85, fontWeight: FontWeight.w800, color: p.text),
        ),
        if (source != null && source!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(height: 1, width: 40, color: p.line(.16)),
          const SizedBox(height: 10),
          Text('${t('المصدر')}: $source',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10.5, height: 1.6, fontWeight: FontWeight.w600, color: p.dim)),
        ],
      ]),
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
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final late = left <= 5;
    final tone = late ? kQuizWrong : gold;
    final v = (left / of).clamp(0.0, 1.0);
    return SizedBox(
      width: 46,
      height: 46,
      child: Stack(alignment: Alignment.center, children: [
        SizedBox(
          width: 46,
          height: 46,
          child: CircularProgressIndicator(
            value: v,
            strokeWidth: 3,
            backgroundColor: p.line(.10),
            valueColor: AlwaysStoppedAnimation<Color>(tone),
          ),
        ),
        Text(
          _ar(math.max(left, 0)),
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: late ? kQuizWrong : p.text),
        ),
      ]),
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
    required this.asked,
    required this.bank,
    this.count = kRoundQuestions,
    this.seconds = kQuestionSeconds,
    this.random,
  });

  final QuizCategory category;
  final int right;
  final int wrong;
  final int missed;
  final int asked;
  final List<QuizQuestion> bank;
  final int count;
  final int seconds;
  final math.Random? random;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
            children: [
              Row(children: [
                IconBox(icon: Icons.close_rounded, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(t('النتيجة'),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
                ),
              ]),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: p.line(.10)),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color.alphaBlend(p.text.withValues(alpha: .055), p.bg),
                      Color.alphaBlend(p.text.withValues(alpha: .015), p.bg),
                    ],
                  ),
                ),
                child: Column(children: [
                  Text(t(category.name), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.dim)),
                  const SizedBox(height: 10),
                  Text(_ar(right * kPointsPerRight),
                      style: TextStyle(fontSize: 44, fontWeight: FontWeight.w900, height: 1.1, color: p.text)),
                  Text(t('نقطة'),
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text2)),
                  const SizedBox(height: 14),
                  CoinPrice(coins: right * kCoinsPerRight, height: 30),
                ]),
              ),
              const SizedBox(height: 16),
              _Row(label: t('جاوبت صح'), value: _ar(right), tone: kQuizRight),
              _Row(label: t('جاوبت غلط'), value: _ar(wrong), tone: kQuizWrong),
              _Row(label: t('خلص الوقت'), value: _ar(missed), tone: null),
              _Row(label: t('الأسئلة'), value: _ar(asked), tone: null),
              const SizedBox(height: 20),
              _Button(
                label: t('جولة تانية'),
                filled: true,
                onTap: () => Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QuizRoundPage(
                      category: category,
                      bank: bank,
                      count: count,
                      seconds: seconds,
                      random: null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _Button(label: t('رجوع'), filled: false, onTap: () => Navigator.pop(context)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.tone});
  final String label;
  final String value;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Color.alphaBlend(p.text.withValues(alpha: .035), p.bg),
        border: Border.all(color: p.line(.08)),
      ),
      child: Row(children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text2)),
        ),
        Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: tone ?? p.text)),
      ]),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.filled, required this.onTap});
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
          color: filled ? gold : Colors.transparent,
          border: Border.all(color: filled ? Colors.transparent : p.line(.18)),
        ),
        child: Text(label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w800,
              color: filled ? const Color(0xFF2A1B00) : p.text,
            )),
      ),
    );
  }
}

String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
