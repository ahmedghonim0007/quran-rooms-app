import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// The gold used for the app wordmark. Light at the top, deep at the bottom,
/// so the letters read as metal rather than as flat yellow.
const List<Color> kWordmarkGold = [
  Color(0xFFF7DFA6),
  Color(0xFFE3B65E),
  Color(0xFFC08A2E),
];

/// «سكون» in gold, with a white wipe that travels down the letters and hands
/// them back to gold, over and over, slowly.
///
/// One pass carries the boundary from above the letters to below them: the
/// first pass has white above the boundary, so white descends and wipes the
/// gold away; the second pass has gold above it, so gold descends and wipes the
/// white away. The two passes join without a jump, because at the end of a pass
/// the colour above the boundary has filled the whole word and that is exactly
/// the state the next pass starts from.
///
/// Arabic ink overshoots the text box, and a [ShaderMask] only paints its
/// shader inside the box it is given, so the masked layers get a padded box
/// while the layout keeps the unpadded size: the text never moves and no pale
/// fringes are left along the tops and tails of the letters.
class GoldWordmark extends StatefulWidget {
  const GoldWordmark({
    super.key,
    this.text = 'سكون',
    this.size = 26,
    this.fontFamily = 'Cairo',
    this.gold = kWordmarkGold,
    this.passMs = 2300,
    this.wipeColor = const Color(0xFFE9E0CC),
    this.wipeOpacity = .92,
    this.debugPhase,
  });

  final String text;
  final double size;
  final String fontFamily;
  final List<Color> gold;

  /// Time for one pass of the boundary, in milliseconds. A full white→gold→
  /// white cycle is two passes.
  final int passMs;

  /// The colour the wash is made of: an off-white, not bright white, so the
  /// pass reads as a wash of light rather than a flash.
  final Color wipeColor;
  final double wipeOpacity;

  /// Pins the wipe at a fixed phase of the full cycle for stills.
  final double? debugPhase;

  @override
  State<GoldWordmark> createState() => _GoldWordmarkState();
}

class _GoldWordmarkState extends State<GoldWordmark> with SingleTickerProviderStateMixin {
  late final AnimationController _wipe = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.passMs * 2),
  );
  AppLifecycleListener? _life;

  bool get _stills => widget.debugPhase != null;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onStateChange: (_) => _sync());
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void dispose() {
    _life?.dispose();
    _wipe.dispose();
    super.dispose();
  }

  /// Runs only while the wordmark is on screen and the app is in the
  /// foreground, so it costs nothing behind another screen.
  void _sync() {
    if (!mounted || _stills) return;
    final visible = TickerMode.of(context);
    final state = SchedulerBinding.instance.lifecycleState;
    final resumed = state == AppLifecycleState.resumed || state == null;
    if (visible && resumed) {
      if (!_wipe.isAnimating) _wipe.repeat();
    } else if (_wipe.isAnimating) {
      _wipe.stop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final phase = (widget.debugPhase ?? _wipe.value) % 1.0;
    final u = phase * 2;
    final pass = u.floor().clamp(0, 1);
    final local = u - pass;
    // The shader box is the padded text box, so the letters only occupy its
    // middle: work out where the ink sits and run the boundary just past it,
    // so a pass is spent crossing the letters instead of crossing empty space.
    // Nastaliq faces (Gulzar) overshoot the text box far more than naskh ones:
    // their ink runs about 1.7x the box height. A generous pad keeps all of it
    // inside the mask, and the boundary below runs wide enough to cross
    // whichever overshoot the chosen face has.
    final pad = widget.size;
    final boxH = widget.size * 1.1 + pad * 2;
    final inkTop = pad / boxH;
    final inkBottom = 1 - inkTop;
    // The boundary turns around exactly where it stops touching the ink (the
    // half-width of the soft edge), so there is no stretch of a pass where the
    // word sits still: white finishes at the bottom and gold starts at the top
    // on the next frame, with no resting phase at either end.
    // A narrow feathered edge: the wash has to read as a moving front, not a
    // hard line, but every unit of band width is a unit of the pass that
    // changes nothing on screen. This keeps that dead stretch under a tenth of
    // a pass while the edge still fades over a few pixels.
    const soft = .03;
    // The boundary turns around exactly on the first and last row of ink, so no
    // part of a pass is spent crossing empty space: the wash finishes at the
    // bottom edge and the gold front is already entering at the top edge.
    const margin = 0.0;
    // The boundary travels from above the ink to below it on every pass, so the
    // colour above it always moves downwards across the letters: white wipes
    // the gold away, then gold wipes the white away.
    final boundary = (inkTop - margin) + (inkBottom - inkTop + margin * 2) * local;
    final whiteAbove = pass == 0;
    final clear = widget.wipeColor.withValues(alpha: 0);
    final white = widget.wipeColor.withValues(alpha: widget.wipeOpacity);

    final a = (boundary - soft).clamp(0.0, 1.0);
    final b = (boundary + soft).clamp(0.0, 1.0);
    final top = whiteAbove ? white : clear;
    final bottom = whiteAbove ? clear : white;
    final wipeColors = b <= 0
        ? [bottom, bottom]
        : a >= 1
            ? [top, top]
            : [top, top, bottom, bottom];
    final wipeStops = wipeColors.length == 2
        ? const [0.0, 1.0]
        : [0.0, a.clamp(0.0, .998), (b.clamp(.002, 1.0)).clamp(.001, 1.0), 1.0];

    final ink = Text(
      widget.text,
      textDirection: TextDirection.rtl,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: widget.fontFamily,
        fontSize: widget.size,
        height: 1.1,
        fontWeight: FontWeight.w700,
        // Fallback ink: a pixel that ever escapes the mask is still gold.
        color: widget.gold.last,
        decoration: TextDecoration.none,
      ),
    );

    Widget gold = ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: widget.gold,
      ).createShader(Rect.fromLTRB(r.left, r.top + pad, r.right, r.bottom - pad)),
      child: Padding(padding: EdgeInsets.symmetric(vertical: pad), child: ink),
    );

    gold = ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: wipeColors,
        stops: wipeStops,
      ).createShader(r),
      child: gold,
    );

    return Stack(clipBehavior: Clip.none, children: [
      Opacity(opacity: 0, child: ink),
      Positioned(left: 0, top: -pad, child: gold),
    ]);
  }
}
