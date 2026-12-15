import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'i18n.dart';
import 'theme.dart';

/// The cosmetics a player can own: a frame around the picture and a coloured
/// title under the name. Both are bought with coins, kept for good, and shown
/// wherever the player is seen.
///
/// Nothing here is paid-only: the coins come from the quiz, and every item is
/// reachable by playing.

/// One frame: a ring drawn around the avatar, in gold or in emerald.
class CosFrame {
  const CosFrame(this.id, this.name, this.price, this.ink, this.style);
  final String id;
  final String name;
  final int price;

  /// Gold or emerald: the metal the ring is drawn in.
  final List<Color> ink;

  /// 0 one ring, 1 two rings, 2 dotted, 3 eight diamonds, 4 laurel.
  final int style;
}

/// One title: a short word shown under the name in its colour.
class CosTitle {
  const CosTitle(this.id, this.word, this.price, this.ink);
  final String id;
  final String word;
  final int price;
  final Color ink;
}

const List<Color> kFrameGold = <Color>[Color(0xFFFFE9AE), Color(0xFFE0B45B), Color(0xFF9A6A1E)];
const List<Color> kFrameEmerald = <Color>[Color(0xFF9FE6C6), Color(0xFF2E9E77), Color(0xFF124C3C)];

const List<CosFrame> kFrames = <CosFrame>[
  CosFrame('ring', 'حلقة ذهبية', 150, kFrameGold, 0),
  CosFrame('double', 'حلقتان', 300, kFrameGold, 1),
  CosFrame('emerald', 'زمردية', 450, kFrameEmerald, 0),
  CosFrame('dotted', 'مرصّعة', 700, kFrameGold, 2),
  CosFrame('crown', 'مكلّلة', 1200, kFrameGold, 3),
  CosFrame('laurel', 'التاج', 2000, kFrameGold, 4),
];

const List<CosTitle> kTitles = <CosTitle>[
  CosTitle('student', 'طالب علم', 100, Color(0xFFE0B45B)),
  CosTitle('reader', 'قارئ', 200, Color(0xFF57C99A)),
  CosTitle('hafiz', 'حافظ', 350, Color(0xFFE0B45B)),
  CosTitle('salik', 'سالك', 500, Color(0xFF57C99A)),
  CosTitle('mujaddid', 'مجدّد', 700, Color(0xFFE0B45B)),
  CosTitle('sadiq', 'صادق', 1000, Color(0xFF57C99A)),
];

CosFrame? frameById(String? id) {
  for (final f in kFrames) {
    if (f.id == id) return f;
  }
  return null;
}

CosTitle? titleById(String? id) {
  for (final t in kTitles) {
    if (t.id == id) return t;
  }
  return null;
}

/// What the player owns and what is on right now. One notifier, saved to the
/// device the moment it changes, so every screen that shows a player redraws.
class Cosmetics {
  Cosmetics({Set<String>? owned, this.frame, this.title}) : owned = owned ?? <String>{};

  final Set<String> owned;
  String? frame;
  String? title;

  bool owns(String id) => owned.contains(id);
}

final ValueNotifier<Cosmetics> cosmetics = ValueNotifier<Cosmetics>(Cosmetics());

/// Reads what the player owns. Called once at start-up, next to the coin
/// balance.
void loadCosmetics(dynamic prefs) {
  try {
    final owned = (prefs?.getString('cos_owned') as String?) ?? '';
    cosmetics.value = Cosmetics(
      owned: owned.isEmpty ? <String>{} : owned.split(',').toSet(),
      frame: prefs?.getString('cos_frame') as String?,
      title: prefs?.getString('cos_title') as String?,
    );
  } catch (_) {}
}

/// Saves the current state. Wired to the notifier, so a purchase or an equip is
/// never left in memory only.
void saveCosmetics(dynamic prefs) {
  final c = cosmetics.value;
  prefs?.setString('cos_owned', c.owned.join(','));
  if (c.frame == null) {
    prefs?.remove('cos_frame');
  } else {
    prefs?.setString('cos_frame', c.frame!);
  }
  if (c.title == null) {
    prefs?.remove('cos_title');
  } else {
    prefs?.setString('cos_title', c.title!);
  }
}

/// Buys an item with the coins the player earned. Returns false when the coins
/// are not enough, and nothing is taken in that case.
bool buyFrame(CosFrame f) {
  if (cosmetics.value.owns(f.id)) return true;
  if (coinBalance.value < f.price) return false;
  coinBalance.value -= f.price;
  final c = cosmetics.value;
  cosmetics.value = Cosmetics(owned: <String>{...c.owned, f.id}, frame: c.frame, title: c.title);
  return true;
}

bool buyTitle(CosTitle t) {
  if (cosmetics.value.owns(t.id)) return true;
  if (coinBalance.value < t.price) return false;
  coinBalance.value -= t.price;
  final c = cosmetics.value;
  cosmetics.value = Cosmetics(owned: <String>{...c.owned, t.id}, frame: c.frame, title: t.id);
  return true;
}

void equipFrame(String id) {
  final c = cosmetics.value;
  cosmetics.value = Cosmetics(owned: c.owned, frame: c.frame == id ? null : id, title: c.title);
}

void equipTitle(String id) {
  final c = cosmetics.value;
  cosmetics.value = Cosmetics(owned: c.owned, frame: c.frame, title: c.title == id ? null : id);
}

/// A picture inside its frame. The frame is drawn, not shipped as an image, so
/// it stays sharp at any size and the same ring is used everywhere.
class FramedAvatar extends StatelessWidget {
  const FramedAvatar({super.key, required this.picture, required this.size, this.frame, this.gap = 3});

  final Widget picture;
  final double size;
  final CosFrame? frame;

  /// The breathing space between the picture and the ring.
  final double gap;

  @override
  Widget build(BuildContext context) {
    final f = frame;
    if (f == null) {
      return SizedBox(width: size, height: size, child: ClipOval(child: SizedBox.expand(child: picture)));
    }
    final ring = size * .075;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: size - ring * 1.2,
            height: size - ring * 1.2,
            child: ClipOval(child: SizedBox.expand(child: picture)),
          ),
          Positioned.fill(child: CustomPaint(painter: _FramePainter(f, gap))),
        ],
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.frame, this.gap);
  final CosFrame frame;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final w = size.width * .075;
    final shader = SweepGradient(
      colors: [frame.ink[0], frame.ink[1], frame.ink[2], frame.ink[1], frame.ink[0]],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(Rect.fromCircle(center: c, radius: r));

    final outer = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..shader = shader
      ..isAntiAlias = true;

    // The ring itself, just inside the box so the stroke never clips.
    canvas.drawCircle(c, r - w / 2 - .5, outer);

    final hair = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, w * .18)
      ..color = frame.ink[0].withValues(alpha: .85);

    switch (frame.style) {
      case 0:
        break;
      case 1:
        canvas.drawCircle(c, r - w - w * .55, hair);
        break;
      case 2:
        canvas.drawCircle(c, r - w - w * .55, hair);
        for (var i = 0; i < 16; i++) {
          final a = i * math.pi / 8;
          canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * (r - w - w * .55),
            w * .30,
            Paint()..color = frame.ink[0],
          );
        }
        break;
      case 3:
        canvas.drawCircle(c, r - w - w * .55, hair);
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4 - math.pi / 2;
          final o = c + Offset(math.cos(a), math.sin(a)) * (r - w * .5);
          final d = w * .55;
          final path = Path()
            ..moveTo(o.dx, o.dy - d)
            ..lineTo(o.dx + d * .62, o.dy)
            ..lineTo(o.dx, o.dy + d)
            ..lineTo(o.dx - d * .62, o.dy)
            ..close();
          canvas.drawPath(path, Paint()..color = frame.ink[0]);
        }
        break;
      case 4:
        canvas.drawCircle(c, r - w - w * .55, hair);
        // laurel leaves: two arcs of small ovals down the sides
        for (var i = 0; i < 9; i++) {
          for (final s in [-1, 1]) {
            final a = -math.pi / 2 + s * (math.pi / 2.6) * (i / 8) + math.pi / 2;
            final o = c + Offset(math.cos(a), math.sin(a)) * (r - w * .5);
            canvas.save();
            canvas.translate(o.dx, o.dy);
            canvas.rotate(a + math.pi / 2);
            canvas.drawOval(
              Rect.fromCenter(center: Offset.zero, width: w * .95, height: w * .45),
              Paint()..color = frame.ink[i.isEven ? 0 : 1],
            );
            canvas.restore();
          }
        }
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.frame.id != frame.id;
}

/// The title under a name, in its colour, with a hairline of the same colour so
/// it reads as a badge rather than as loose text.
class TitleBadge extends StatelessWidget {
  const TitleBadge({super.key, required this.title, this.fontSize = 11});
  final CosTitle title;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: fontSize * .8, vertical: fontSize * .22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(fontSize),
        color: title.ink.withValues(alpha: .12),
        border: Border.all(color: title.ink.withValues(alpha: .55), width: .9),
      ),
      child: Text(
        t(title.word),
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          height: 1.2,
          color: title.ink,
        ),
      ),
    );
  }
}

/// A small preview of a frame, used by the store cards.
class FramePreview extends StatelessWidget {
  const FramePreview({super.key, required this.frame, required this.size});
  final CosFrame frame;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return FramedAvatar(
      size: size,
      frame: frame,
      picture: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color.alphaBlend(p.tint(.14), p.raised),
        ),
        child: Icon(Icons.person_rounded, size: size * .52, color: p.icon.withValues(alpha: .85)),
      ),
    );
  }
}
