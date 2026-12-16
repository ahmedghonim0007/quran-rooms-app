
import 'package:flutter/material.dart';

import 'theme.dart';

/// The coin balance the home pill shows. It is the app's own counter and it
/// starts at 0; nothing feeds it. Coins are only ever meant to come from the
/// store, and the store does not exist yet, so the number stays where it is
/// until the coin system is built. It lives on the device so it never moves on
/// its own.
final ValueNotifier<int> coinBalance = ValueNotifier<int>(0);

/// The gold of the coin counter, in one place so the pill, the pile and the
/// shimmer all read as the same metal.
const Color kCoinGoldLight = Color(0xFFFFEBB4);
const Color kCoinGold = Color(0xFFF0CB6C);
const Color kCoinGoldMid = Color(0xFFD9A331);
const Color kCoinGoldDark = Color(0xFF8A5E12);

/// The coin as a price. It is the same stack the counter pill shows, at the
/// same ratio of the pill's height, so the balance and a price can never drift
/// into two different coins.
class CoinPrice extends StatelessWidget {
  const CoinPrice({super.key, required this.coins, this.height = 24});

  final int coins;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      height: height,
      padding: EdgeInsetsDirectional.only(start: height * .36, end: height * .22),
      decoration: BoxDecoration(
        color: p.line(.05),
        borderRadius: BorderRadius.circular(height * .5),
        border: Border.all(color: p.line(.12)),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(
          _arNum(coins),
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: height * .52,
            fontWeight: FontWeight.w800,
            color: p.text2,
            height: 1.1,
          ),
        ),
        SizedBox(width: height * .22),
        CoinPile(size: height * .78),
      ]),
    );
  }
}

String _arNum(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// The coin stack and its laurel, cut from the design reference and shipped as
/// an asset, with a soft band of light that travels down it.
class CoinPile extends StatelessWidget {
  const CoinPile({super.key, this.size = 32, this.shimmer = 0});

  final double size;

  /// 0 → the highlight sits above the pile, 1 → below it.
  final double shimmer;

  static const double _aspect = 360 / 272;

  @override
  Widget build(BuildContext context) {
    final h = size, w = size * _aspect;
    Widget art() => Image.asset(
          'assets/coin_stack.png',
          width: w,
          height: h,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        );
    return RepaintBoundary(
      child: SizedBox(
        width: w,
        height: h,
        child: Stack(children: [
          Positioned.fill(child: art()),
          if (shimmer > 0 && shimmer < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: Opacity(
                  opacity: .30,
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) {
                      final band = h * .42;
                      final y = -band + (h + band) * shimmer;
                      return const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.white, Colors.transparent],
                        stops: [0.0, 0.5, 1.0],
                      ).createShader(Rect.fromLTWH(0, y, r.width, band));
                    },
                    child: ColorFiltered(
                      colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
                      child: art(),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The coin counter that sits in the home header: a dark pill with a gold
/// border, a "+" on the leading edge, the count, and the coin pile trailing.
/// The highlight sweeps across the pile and back, slowly, and only while the
/// pill is actually on screen.
class CoinCounterPill extends StatefulWidget {
  const CoinCounterPill({
    super.key,
    required this.coins,
    this.onAdd,
    this.height = 40,
    this.sweep = const Duration(milliseconds: 3600),
    this.debugSweep,
  });

  final int coins;
  final VoidCallback? onAdd;
  final double height;

  /// One pass of the highlight, left to right. It runs back again, so a full
  /// there-and-back cycle is twice this.
  final Duration sweep;

  /// Pins the highlight at one point of its sweep instead of animating it, for
  /// still frames. Never set in the app.
  final double? debugSweep;

  @override
  State<CoinCounterPill> createState() => _CoinCounterPillState();
}

class _CoinCounterPillState extends State<CoinCounterPill> with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.sweep);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _sync();

  /// The sweep only runs while someone can see it: no ticker when the app is
  /// in the background, and none when this screen is covered (TickerMode is
  /// off), so a hidden home screen costs nothing.
  void _sync() {
    if (widget.debugSweep != null) return;
    final visible = TickerMode.of(context) &&
        (WidgetsBinding.instance.lifecycleState == null ||
            WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed);
    if (visible && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!visible && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _c.dispose();
    super.dispose();
  }

  static String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final h = widget.height;
    return Container(
      height: h,
      // The pill is dark ink on the dark looks and a warm cream on the light
      // ones, so the same gold reads on both instead of a black chip sitting on
      // the paper.
      decoration: BoxDecoration(
        color: p.dark ? const Color(0xFF14100C) : const Color(0xFFFBF4E2),
        borderRadius: BorderRadius.circular(h * .30),
        border: Border.all(
          color: kCoinGoldMid.withValues(alpha: p.dark ? .85 : .95),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: kCoinGoldMid.withValues(alpha: p.dark ? .18 : .22),
            blurRadius: 12,
            spreadRadius: 1,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: p.dark ? .35 : .10),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        // the "+" on the leading edge
        GestureDetector(
          onTap: widget.onAdd,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: h * .20),
            // The pale gold is a highlight on the dark chip; on the cream one it
            // disappears, so the light look draws the same mark in the deeper
            // gold the border uses.
            child: Icon(
              Icons.add_rounded,
              size: h * .50,
              color: p.dark ? kCoinGoldLight : kCoinGoldMid,
            ),
          ),
        ),
        Container(
          width: 1,
          height: h * .52,
          color: kCoinGoldMid.withValues(alpha: p.dark ? .35 : .55),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: h * .22),
          child: Text(
            _ar(widget.coins),
            style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: h * .40,
                fontWeight: FontWeight.w800,
                color: p.text,
                height: 1.1,
                decoration: TextDecoration.none),
          ),
        ),
        AnimatedBuilder(
          animation: _c,
          builder: (c, _) => Padding(
            padding: EdgeInsetsDirectional.only(end: h * .18),
            child: CoinPile(size: h * .78, shimmer: widget.debugSweep ?? _c.value),
          ),
        ),
      ]),
    );
  }
}
