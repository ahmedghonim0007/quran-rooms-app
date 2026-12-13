import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'i18n.dart';
import 'makhraj.dart';
import 'makhraj_diagram.dart';
import 'main.dart' show Backdrop;
import 'theme.dart';

/// التجويد ومخارج الحروف: the course on one side, the mouth on the other.
class TajweedPage extends StatefulWidget {
  const TajweedPage({super.key});

  @override
  State<TajweedPage> createState() => _TajweedPageState();
}

class _TajweedPageState extends State<TajweedPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(t('التجويد ومخارج الحروف'),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 17)),
        ),
        body: Column(children: [
          _tabs(p),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _tab == 0 ? const _CourseTab(key: ValueKey('c')) : const _MakharijTab(key: ValueKey('m')),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _tabs(Pal p) {
    Widget one(int i, String label) {
      final on = _tab == i;
      return Expanded(
        child: GestureDetector(
          onTap: () => setState(() => _tab = i),
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(13),
              color: on ? p.accent : Colors.transparent,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: on ? p.onAccent : p.text2,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          color: p.raised,
          border: Border.all(color: p.line(.09)),
        ),
        child: Row(children: [
          one(0, t('تعليم التجويد')),
          one(1, t('مخارج الحروف')),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------- التجويد

class _CourseTab extends StatelessWidget {
  const _CourseTab({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    if (kTajweedCourse.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              color: p.raised,
              border: Border.all(color: p.line(.09)),
            ),
            child: Column(children: [
              Container(
                width: 74,
                height: 74,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: p.tint(.14),
                  border: Border.all(color: p.tint(.45), width: 1.2),
                ),
                child: Icon(Icons.play_arrow_rounded, color: p.accent, size: 40),
              ),
              const SizedBox(height: 16),
              Text(t('الحلقات هتتضاف هنا'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 8),
              Text(
                t('كورس التجويد كامل، مقسّم حلقات: كل حلقة باسمها ومدتها، وتتفرج عليها جوه التطبيق.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 1.9, color: p.text2),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: p.tint(.12),
                ),
                child: Text(t('قيد التجهيز'),
                    style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.accent)),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          _row(p, Icons.format_list_numbered_rounded, t('حلقات مرتّبة'),
              t('كل حلقة برقمها واسمها ومدتها، وتمشي فيها بالترتيب.')),
          _row(p, Icons.play_circle_outline_rounded, t('تشغيل جوه التطبيق'),
              t('الحلقة تفتح على مشغّل كامل الشاشة، بنفس مظهر التطبيق.')),
          _row(p, Icons.school_outlined, t('مع مخارج الحروف'),
              t('جنب كل حكم، تشوف شكل الفم واللسان في الحرف اللي بتتعلمه.')),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        for (final s in kTajweedCourse) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
            child: Text(s.title,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
          ),
          for (var i = 0; i < s.lessons.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: _LessonCard(lesson: s.lessons[i], index: i + 1),
            ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _row(Pal p, IconData icon, String title, String sub) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: p.raised,
            border: Border.all(color: p.line(.07)),
          ),
          child: Row(children: [
            Icon(icon, size: 21, color: p.accent),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 3),
                Text(sub, style: TextStyle(fontSize: 12, height: 1.7, color: p.text2)),
              ]),
            ),
          ]),
        ),
      );
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.lesson, required this.index});
  final TajweedLesson lesson;
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: lesson.src.isEmpty
          ? null
          : () => Navigator.push(context, MaterialPageRoute(builder: (_) => TajweedLessonPage(lesson: lesson))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: p.raised,
          border: Border.all(color: p.line(.09)),
        ),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: p.tint(.14),
              border: Border.all(color: p.tint(.34)),
            ),
            child: Text('$index',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accent)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lesson.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.5, color: p.text)),
              if (lesson.note.isNotEmpty || lesson.minutes > 0) ...[
                const SizedBox(height: 3),
                Text(
                  lesson.note.isNotEmpty ? lesson.note : t('${lesson.minutes} دقيقة'),
                  style: TextStyle(fontSize: 11.5, color: p.text2),
                ),
              ],
            ]),
          ),
          Icon(Icons.play_circle_fill_rounded, color: p.accent, size: 26),
        ]),
      ),
    );
  }
}

class TajweedLessonPage extends StatefulWidget {
  const TajweedLessonPage({super.key, required this.lesson});
  final TajweedLesson lesson;

  @override
  State<TajweedLessonPage> createState() => _TajweedLessonPageState();
}

class _TajweedLessonPageState extends State<TajweedLessonPage> {
  VideoPlayerController? _vc;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.lesson.src));
    try {
      await c.initialize();
      await c.setLooping(false);
      await c.play();
      if (!mounted) return;
      setState(() => _vc = c);
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _vc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final vc = _vc;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(widget.lesson.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.text, fontSize: 15, fontWeight: FontWeight.w600)),
        ),
        body: Column(children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: _failed
                  ? Center(
                      child: Text(t('الحلقة مش راضية تفتح'),
                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    )
                  : vc == null
                      ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                      : GestureDetector(
                          onTap: () => setState(() => vc.value.isPlaying ? vc.pause() : vc.play()),
                          child: Stack(alignment: Alignment.center, children: [
                            VideoPlayer(vc),
                            if (!vc.value.isPlaying)
                              Container(
                                width: 58,
                                height: 58,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black.withValues(alpha: .45),
                                ),
                                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
                              ),
                          ]),
                        ),
            ),
          ),
          if (vc != null)
            VideoProgressIndicator(vc, allowScrubbing: true, colors: VideoProgressColors(playedColor: p.accent)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.lesson.title,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: p.text)),
              if (widget.lesson.note.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(widget.lesson.note, style: TextStyle(fontSize: 12.5, height: 1.8, color: p.text2)),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

// ------------------------------------------------------------ مخارج الحروف

class _MakharijTab extends StatefulWidget {
  const _MakharijTab({super.key});

  @override
  State<_MakharijTab> createState() => _MakharijTabState();
}

class _MakharijTabState extends State<_MakharijTab> with TickerProviderStateMixin {
  String _letter = 'ل';
  late MakhrajPose _from = makhrajOf(_letter).pose;
  late MakhrajPose _to = makhrajOf(_letter).pose;
  late final AnimationController _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 780));
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _move.dispose();
    _loop.dispose();
    super.dispose();
  }

  void _pick(String letter) {
    if (letter == _letter) {
      _move.forward(from: 0);
      return;
    }
    setState(() {
      _from = _poseNow;
      _to = makhrajOf(letter).pose;
      _letter = letter;
    });
    _move.forward(from: 0);
  }

  MakhrajPose get _poseNow => MakhrajPose.lerp(_from, _to, Curves.easeInOutCubic.transform(_move.value));

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final m = makhrajOf(_letter);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
      children: [
        AnimatedBuilder(
          animation: Listenable.merge([_move, _loop]),
          builder: (_, __) {
            final pose = _poseNow;
            return Container(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: p.raised,
                border: Border.all(color: p.line(.09)),
              ),
              child: Column(children: [
                Row(children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: p.tint(.14),
                      border: Border.all(color: p.tint(.40)),
                    ),
                    child: Text(_letter,
                        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 30, height: 1.1, color: p.accent)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.name,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                      const SizedBox(height: 4),
                      Text('${t('المخرج')}: ${m.general} · ${m.letters.join(' ')}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.text2)),
                    ]),
                  ),
                  IconButton(
                    onPressed: () => _move.forward(from: 0),
                    icon: Icon(Icons.replay_rounded, color: p.accent, size: 22),
                    tooltip: t('أعد'),
                  ),
                ]),
                const SizedBox(height: 4),
                MakhrajDiagram(pose: pose, phase: _loop.value, height: 198),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: p.tint(.09),
                  ),
                  child: Row(children: [
                    Text(t('مثال'),
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.dim)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(m.example,
                          textAlign: TextAlign.right,
                          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 17, color: p.text)),
                    ),
                  ]),
                ),
              ]),
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: p.raised,
            border: Border.all(color: p.line(.07)),
          ),
          child: Text(m.how, style: TextStyle(fontSize: 13, height: 1.95, color: p.text2)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 10),
          child: Row(children: [
            Text(t('الحروف'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(width: 8),
            Text(t('اضغط على أي حرف'),
                style: TextStyle(fontSize: 11.5, color: p.dim)),
          ]),
        ),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [for (final l in kLetters) _chip(p, l)],
        ),
      ],
    );
  }

  Widget _chip(Pal p, String letter) {
    final on = letter == _letter;
    return GestureDetector(
      onTap: () => _pick(letter),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 41,
        height: 43,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          color: on ? p.accent : Color.alphaBlend(p.accent.withValues(alpha: p.dark ? 0 : .07), p.raised),
          border: Border.all(color: on ? p.accent : p.line(p.dark ? .10 : .22)),
        ),
        child: Text(
          letter,
          style: TextStyle(
            fontFamily: 'AmiriQuran',
            fontSize: 21,
            height: 1.2,
            color: on ? p.onAccent : p.text,
          ),
        ),
      ),
    );
  }
}
