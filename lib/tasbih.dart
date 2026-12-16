import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhan_plan.dart' show arDigits;
import 'i18n.dart';
import 'theme.dart';
import 'ui_sound.dart';

/// The electronic misbaha: one dhikr at a time, a ring of beads that steps back
/// with every tap, and a running total that never resets with the round.
///
/// The look is the one he drew: an emerald card with gold corners carrying the
/// dhikr and its virtue, a gold ring of beads around a pale disc, the count in
/// the middle, and the target under it. The whole screen follows the app's look,
/// so it is the same object at noon and at night.
///
/// The library is vocalised by hand and each entry carries the hadith it comes
/// from, with its degree named where the narration is not in the two Sahihs.

/// One dhikr of the misbaha, with the virtue that belongs to it.
class TasbihDhikr {
  const TasbihDhikr(this.text, this.virtue);
  final String text;
  final String virtue;
}

const List<TasbihDhikr> kTasbihAdhkar = <TasbihDhikr>[
  TasbihDhikr('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      'مَنْ قَالَهَا مِائَةَ مَرَّةٍ حُطَّتْ خَطَايَاهُ وَإِنْ كَانَتْ مِثْلَ زَبَدِ الْبَحْرِ — متفق عليه'),
  TasbihDhikr('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
      'كَلِمَتَانِ خَفِيفَتَانِ عَلَى اللِّسَانِ، ثَقِيلَتَانِ فِي الْمِيزَانِ، حَبِيبَتَانِ إِلَى الرَّحْمَنِ — متفق عليه'),
  TasbihDhikr('سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ',
      'أَحَبُّ الْكَلَامِ إِلَى اللَّهِ أَرْبَعٌ: سُبْحَانَ اللَّهِ، وَالْحَمْدُ لِلَّهِ، وَلَا إِلَهَ إِلَّا اللَّهُ، وَاللَّهُ أَكْبَرُ — رواه مسلم'),
  TasbihDhikr('لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
      'مَنْ قَالَهَا عَشْرَ مَرَّاتٍ كَانَ كَمَنْ أَعْتَقَ أَرْبَعَ أَنْفُسٍ مِنْ وَلَدِ إِسْمَاعِيلَ — رواه مسلم'),
  TasbihDhikr('لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ', 'كَنْزٌ مِنْ كُنُوزِ الْجَنَّةِ — متفق عليه'),
  TasbihDhikr('أَسْتَغْفِرُ اللَّهَ وَأَتُوبُ إِلَيْهِ',
      'مَنْ لَزِمَ الِاسْتِغْفَارَ جَعَلَ اللَّهُ لَهُ مِنْ كُلِّ هَمٍّ فَرَجًا، وَمِنْ كُلِّ ضِيقٍ مَخْرَجًا — رواه أبو داود، حسن'),
  TasbihDhikr('اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلَّا أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي، فَاغْفِرْ لِي، فَإِنَّهُ لَا يَغْفِرُ الذُّنُوبَ إِلَّا أَنْتَ',
      'سَيِّدُ الِاسْتِغْفَارِ: مَنْ قَالَهَا مُوقِنًا بِهَا حِينَ يُصْبِحُ فَمَاتَ مِنْ يَوْمِهِ دَخَلَ الْجَنَّةَ — رواه البخاري'),
  TasbihDhikr('اللَّهُمَّ صَلِّ وَسَلِّمْ عَلَى نَبِيِّنَا مُحَمَّدٍ',
      'مَنْ صَلَّى عَلَيَّ صَلَاةً صَلَّى اللَّهُ عَلَيْهِ بِهَا عَشْرًا — رواه مسلم'),
  TasbihDhikr('سُبْحَانَ اللَّهِ وَبِحَمْدِهِ عَدَدَ خَلْقِهِ، وَرِضَا نَفْسِهِ، وَزِنَةَ عَرْشِهِ، وَمِدَادَ كَلِمَاتِهِ',
      'قَالَهَا النَّبِيُّ ﷺ لِجُوَيْرِيَةَ: لَقَدْ قُلْتُ بَعْدَكِ أَرْبَعَ كَلِمَاتٍ لَوْ وُزِنَتْ بِمَا قُلْتِ لَوَزَنَتْهُنَّ — رواه مسلم'),
  TasbihDhikr('أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ',
      'أَمَرَ اللَّهُ بِهِ فِي كِتَابِهِ: ﴿وَاسْتَغْفِرُوا اللَّهَ إِنَّ اللَّهَ غَفُورٌ رَحِيمٌ﴾'),
  TasbihDhikr('أَسْتَغْفِرُ اللَّهَ الْعَظِيمَ الَّذِي لَا إِلَهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ وَأَتُوبُ إِلَيْهِ',
      'مَنْ قَالَهَا غُفِرَتْ ذُنُوبُهُ وَإِنْ كَانَ فَرَّ مِنَ الزَّحْفِ — رواه أبو داود والترمذي، حسن'),
  TasbihDhikr('لَا إِلَهَ إِلَّا اللَّهُ', 'أَفْضَلُ الذِّكْرِ: لَا إِلَهَ إِلَّا اللَّهُ — رواه الترمذي، حسن'),
];

class TasbihPage extends StatefulWidget {
  const TasbihPage({super.key});

  @override
  State<TasbihPage> createState() => _TasbihPageState();
}

class _TasbihPageState extends State<TasbihPage> with SingleTickerProviderStateMixin {
  static const String _kIndex = 'tasbih_dhikr';
  static const String _kTarget = 'tasbih_target';
  static const String _kTotal = 'tasbih_total';
  static const String _kSound = 'tasbih_sound';

  int _at = 0;

  /// The bead's own tick, on unless he turns it off from the speaker in the
  /// corner. It rides the same instant as the turn, so the sound and the step
  /// are one thing.
  bool _sound = true;
  int _count = 0;
  int _target = 33;
  int _total = 0;
  int _rounds = 0;

  /// The ring turns a step backwards on every tap, so the bead that was under
  /// his thumb is the one that moves away: it is a ring being pulled, not a
  /// wheel being pushed.
  late final AnimationController _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));
  late Animation<double> _from = const AlwaysStoppedAnimation<double>(0);
  late Animation<double> _to = const AlwaysStoppedAnimation<double>(0);

  static const int _beads = 33;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final at = p.getInt(_kIndex) ?? 0;
    if (!mounted) return;
    setState(() {
      _at = at < 0 || at >= kTasbihAdhkar.length ? 0 : at;
      _target = p.getInt(_kTarget) ?? 33;
      _total = p.getInt(_kTotal) ?? 0;
      _sound = p.getBool(_kSound) ?? true;
    });
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kIndex, _at);
    await p.setInt(_kTarget, _target);
    await p.setInt(_kTotal, _total);
    await p.setBool(_kSound, _sound);
  }

  void _tap() {
    HapticFeedback.selectionClick();
    if (_sound) UiSound.i.tick();
    final free = _target == 0;
    setState(() {
      _count++;
      _total++;
      if (!free && _count > _target) {
        _count = 1;
        _rounds++;
      }
    });
    if (!free && _count == _target && _sound) UiSound.i.complete();
    // One step back per tap, from wherever the ring has arrived.
    final step = (2 * math.pi) / _beads;
    final now = _turn.value;
    _from = AlwaysStoppedAnimation<double>(now);
    _to = AlwaysStoppedAnimation<double>(now - step);
    _turn.forward(from: 0).then((_) {
      if (!mounted) return;
      // Fold the finished step into a value that stays small, so the ring keeps
      // turning for ever without the angle growing into a long number.
      _turn.value = (now - step) % (2 * math.pi);
    });
    _save();
  }

  void _reset() {
    HapticFeedback.mediumImpact();
    setState(() {
      _count = 0;
      _rounds = 0;
    });
  }

  void _pickTarget(int t) {
    setState(() {
      _target = t;
      _count = 0;
    });
    _save();
  }

  Future<void> _pickDhikr() async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _DhikrSheet(at: _at),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _at = picked;
      _count = 0;
    });
    _save();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final d = kTasbihAdhkar[_at];
    final free = _target == 0;
    final done = !free && _count >= _target;
    final progress = free ? 0.0 : (_count / _target).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 16, 0),
            child: Row(children: [
              IconButton(
                onPressed: () => Navigator.maybePop(context),
                icon: Icon(Icons.arrow_forward_rounded, color: p.icon, size: 22),
              ),
              const Spacer(),
              IconButton(
                onPressed: () {
                  setState(() => _sound = !_sound);
                  _save();
                },
                tooltip: t('صوت التكة'),
                icon: Icon(_sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                    color: _sound ? p.icon : p.dim, size: 21),
              ),
              _totalChip(p),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
            child: Row(children: [
              Expanded(
                child: Text(t('المسبحة الإلكترونية'),
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text)),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: _dhikrCard(p, d),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: Center(
              child: LayoutBuilder(builder: (c, box) {
                final side = math.min(box.maxWidth - 24, box.maxHeight - 6);
                return GestureDetector(
                  onTap: _tap,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: side,
                    height: side,
                    child: AnimatedBuilder(
                      animation: _turn,
                      builder: (_, _) {
                        final angle = _from.value + (_to.value - _from.value) * Curves.easeOutCubic.transform(_turn.value);
                        return CustomPaint(
                          painter: _RingPainter(
                            p: p,
                            angle: angle,
                            progress: progress,
                            beads: _beads,
                            done: done,
                          ),
                          child: Center(
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(
                                '$_count',
                                style: TextStyle(
                                  fontSize: side * .21,
                                  fontWeight: FontWeight.w900,
                                  color: done ? p.accent : _emerald(p),
                                  height: 1.0,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                free ? t('حر') : '${t('الهدف')} ${arDigits('$_target')}',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text2),
                              ),
                              if (_rounds > 0) ...[
                                const SizedBox(height: 4),
                                Text('${t('ختمات')}: ${arDigits('$_rounds')}',
                                    style: TextStyle(fontSize: 11, color: p.dim)),
                              ] else if (_count == 0) ...[
                                const SizedBox(height: 8),
                                Text(t('اضغط هنا للتسبيح'), style: TextStyle(fontSize: 11, color: p.dim)),
                              ],
                            ]),
                          ),
                        );
                      },
                    ),
                  ),
                );
              }),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Row(children: [
              for (final v in <int>[33, 100, 1000, 0]) ...[
                _pill(p, v == 0 ? t('حر') : arDigits('$v'), selected: _target == v, onTap: () => _pickTarget(v)),
                const SizedBox(width: 8),
              ],
              const Spacer(),
              _pill(p, t('تصفير'), icon: Icons.replay_rounded, onTap: _reset),
            ]),
          ),
        ]),
      ),
    );
  }

  Color _emerald(Pal p) => p.dark ? const Color(0xFF2FBF86) : const Color(0xFF0B5C3D);

  Widget _totalChip(Pal p) => Container(
        padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
        decoration: BoxDecoration(
          color: Color.alphaBlend(p.tint(.08), p.raised),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.tint(.30)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.blur_circular_rounded, size: 15, color: p.accent),
          const SizedBox(width: 7),
          Text(t('المجموع الكلي'),
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.text.withValues(alpha: .72))),
          const SizedBox(width: 6),
          // The number stands on its own, so a lone Arabic zero is never read
          // as a stray mark after a colon.
          Text(_grouped(_total),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: p.text)),
        ]),
      );

  Widget _dhikrCard(Pal p, TasbihDhikr d) {
    final gold = themeGold(p);
    return GestureDetector(
      onTap: _pickDhikr,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF0F5F42), Color(0xFF0A3F2C)],
          ),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: gold.withValues(alpha: .55), width: 1.2),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: p.dark ? .35 : .16), blurRadius: 18, offset: const Offset(0, 8)),
          ],
        ),
        child: CustomPaint(
          painter: _CornerOrnaments(color: gold.withValues(alpha: .5)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(children: [
              Container(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(t('الذكر الحالي'), style: TextStyle(fontSize: 11, color: gold, fontWeight: FontWeight.w700)),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: gold),
                ]),
              ),
              const SizedBox(height: 8),
              Text(
                d.text,
                textAlign: TextAlign.center,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: d.text.length > 120 ? 13.5 : (d.text.length > 60 ? 16 : (d.text.length > 34 ? 19 : 23)),
                  height: 1.55,
                  color: gold,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (d.virtue.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  d.virtue,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontFamily: 'AmiriText', fontSize: 12, height: 1.5, color: Colors.white.withValues(alpha: .86)),
                ),
              ],
            ]),
          ),
        ),
      ),
    );
  }

  Widget _pill(Pal p, String label, {bool selected = false, IconData? icon, VoidCallback? onTap}) {
    final bg = selected ? p.accent : Color.alphaBlend(p.tint(.05), p.raised);
    final fg = selected ? p.onAccent : p.text;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: EdgeInsets.fromLTRB(icon != null ? 10 : 16, 9, 16, 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: selected ? Colors.transparent : p.line(.16)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: fg),
            const SizedBox(width: 5),
          ],
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fg)),
        ]),
      ),
    );
  }
}

String _grouped(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('٬');
    b.write(s[i]);
  }
  return arDigits(b.toString());
}

/// The ring: a gold track, thirty-three beads that fill as the count climbs,
/// and a pale disc with the app's own quiet pattern inside it.
class _RingPainter extends CustomPainter {
  _RingPainter({required this.p, required this.angle, required this.progress, required this.beads, required this.done});

  final Pal p;
  final double angle;
  final double progress;
  final int beads;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final gold = p.gold ?? const [Color(0xFFE6CE93), Color(0xFFB98F3C)];
    final goldA = gold.first;
    final goldB = gold.last;

    // The pale disc the count sits on.
    final disc = Paint()
      ..shader = RadialGradient(
        colors: p.dark
            ? [Color.alphaBlend(p.tint(.10), p.raised), Color.alphaBlend(p.tint(.03), p.bg)]
            : [const Color(0xFFFBF7EC), const Color(0xFFF1E9D6)],
      ).createShader(Rect.fromCircle(center: c, radius: r * .78));
    canvas.drawCircle(c, r * .78, disc);

    // The pattern inside: eight petals of a rosette and two quiet rings, drawn
    // thin so it never competes with the number.
    final petal = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = (p.dark ? goldA : const Color(0xFFB98F3C)).withValues(alpha: p.dark ? .10 : .14);
    for (var i = 0; i < 8; i++) {
      final a = (2 * math.pi / 8) * i;
      final tip = c + Offset(math.cos(a), math.sin(a)) * (r * .66);
      final ctrl = c + Offset(math.cos(a + .55), math.sin(a + .55)) * (r * .46);
      final ctrl2 = c + Offset(math.cos(a - .55), math.sin(a - .55)) * (r * .46);
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(ctrl2.dx, ctrl2.dy, c.dx, c.dy),
        petal,
      );
    }
    canvas.drawCircle(c, r * .70, petal);
    canvas.drawCircle(c, r * .34, petal);

    // The gold track the beads sit on: a thin line, so the beads are what the
    // eye reads, and a second hairline inside it for depth.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * .022
      ..shader = SweepGradient(
        colors: [goldB, goldA, goldB, goldA, goldB],
        stops: const [0, .25, .5, .75, 1],
      ).createShader(Rect.fromCircle(center: c, radius: r * .88));
    canvas.drawCircle(c, r * .88, track);
    canvas.drawCircle(
      c,
      r * .82,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..color = goldB.withValues(alpha: p.dark ? .45 : .55),
    );

    // The beads: a ring of them, the ones already counted lit.
    final step = (2 * math.pi) / beads;
    for (var i = 0; i < beads; i++) {
      final a = -math.pi / 2 + angle + step * i;
      final at = c + Offset(math.cos(a), math.sin(a)) * (r * .88);
      final filled = progress > 0 && (i / beads) < progress;
      final bead = Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.35),
          colors: filled
              ? [goldA, goldB]
              : [goldA.withValues(alpha: p.dark ? .55 : .75), goldB.withValues(alpha: p.dark ? .45 : .62)],
        ).createShader(Rect.fromCircle(center: at, radius: r * .055));
      canvas.drawCircle(at, r * .045, bead);
    }

    // The mark where the count started, so a round has a beginning.
    final startA = -math.pi / 2 + angle;
    final startAt = c + Offset(math.cos(startA), math.sin(startA)) * (r * .88);
    canvas.drawCircle(
        startAt,
        r * .068,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .012
          ..color = (done ? p.accent : goldA).withValues(alpha: .95));
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.angle != angle || old.progress != progress || old.done != done || old.p != p;
}

/// The gold corner flourishes of the card, drawn as two arcs per corner.
class _CornerOrnaments extends CustomPainter {
  _CornerOrnaments({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = color;
    const inset = 7.0;
    const len = 26.0;
    void corner(Offset o, double dx, double dy) {
      final path = Path()
        ..moveTo(o.dx, o.dy + dy * len)
        ..quadraticBezierTo(o.dx, o.dy, o.dx + dx * len, o.dy);
      canvas.drawPath(path, paint);
      canvas.drawPath(
        Path()
          ..moveTo(o.dx + dx * 6, o.dy + dy * 6)
          ..quadraticBezierTo(o.dx + dx * 6, o.dy + dy * 6, o.dx + dx * 20, o.dy + dy * 6),
        paint..strokeWidth = .8,
      );
    }

    corner(const Offset(inset, inset), 1, 1);
    corner(Offset(size.width - inset, inset), -1, 1);
    corner(Offset(size.width - inset, size.height - inset), -1, -1);
    corner(Offset(inset, size.height - inset), 1, -1);
  }

  @override
  bool shouldRepaint(_CornerOrnaments old) => old.color != color;
}

/// The list of adhkar the misbaha can carry: the library first, then his own,
/// with the door to add one at the top.
class _DhikrSheet extends StatelessWidget {
  const _DhikrSheet({required this.at});
  final int at;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = themeGold(p);
    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .74),
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: p.line(.12)),
      ),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: p.line(.2), borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          Text(t('أذكار التسبيح'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
              itemCount: kTasbihAdhkar.length,
              itemBuilder: (_, i) {
                final d = kTasbihAdhkar[i];
                final on = i == at;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => Navigator.pop(context, i),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        color: on ? Color.alphaBlend(p.tint(.10), p.surface) : p.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: on ? p.tint(.45) : p.line(.10)),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(d.text,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: 'AmiriQuran',
                                  fontSize: d.text.length > 120 ? 14 : 16,
                                  height: 1.6,
                                  color: on ? gold : p.text,
                                )),
                            const SizedBox(height: 3),
                            Text(d.virtue,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'AmiriText', fontSize: 11.5, height: 1.5, color: p.dim)),
                          ]),
                        ),
                        if (on) Icon(Icons.check_circle_rounded, size: 18, color: p.accent),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}
