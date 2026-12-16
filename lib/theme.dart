import 'package:flutter/material.dart';
import 'i18n.dart';

class Pal extends ThemeExtension<Pal> {
  const Pal({
    required this.key, required this.name, required this.dark, required this.bg,
    required this.surface, required this.raised, required this.text, required this.text2,
    required this.dim, required this.accent, required this.onAccent, required this.icon,
    this.gold,
    this.lift = 1,
  });
  final String key, name;
  final bool dark;
  final Color bg, surface, raised, text, text2, dim, accent, onAccent, icon;

  /// The look's own gold, two stops, for the frames and the headings. Only the
  /// looks that are built around gold carry it; the rest keep a flat accent.
  final List<Color>? gold;

  /// How far daylight brightens this look: 1 is the usual lift, and a look that
  /// should stay deep at noon lowers it instead of going pale.
  final double lift;
  @override
  Pal copyWith() => this;
  @override
  Pal lerp(ThemeExtension<Pal>? other, double t) => this;
  Color tint(double a) => accent.withValues(alpha: a);
  Color line([double a = .1]) => (dark ? Colors.white : Colors.black).withValues(alpha: a);
}

/// The ground a card or a tile sits on, built from the look's own colour: the
/// surface with a little of the accent over it, falling to the page. Cards and
/// tiles share it, so every section of a screen belongs to the same look
/// instead of a grey wash sitting beside the look's own card.
List<Color> Function(Pal p)? sectionGroundOverride;

List<Color> sectionGround(Pal p) {
  final o = sectionGroundOverride;
  if (o != null) return o(p);
  return p.dark
      ? [
          Color.alphaBlend(p.text.withValues(alpha: .075), p.bg),
          Color.alphaBlend(p.text.withValues(alpha: .035), p.bg),
        ]
      : [p.raised, p.raised];
}

/// The gold the app draws with. The dark looks carry their own; the light ones
/// carry none, and a pale gold washes out on cream, so they take a deeper one.
/// Everything that draws gold asks for it here, so no screen keeps a pale gold
/// that only worked on the dark page.
Color themeGold(Pal p) =>
    p.gold?.first ?? (p.dark ? p.accent : const Color(0xFF9C7A34));

/// The social section's gold. The looks built around gold carry theirs; on the
/// light looks, which carry none, the home screen's own gold stands in, so the
/// section keeps the same accent on the cream page as the rest of the app.
Color socialGold(Pal p) =>
    p.gold?.first ?? (p.dark ? p.accent : const Color(0xFF9C7A34));

/// The state the section marks as chosen or as his: the look's own accent, which
/// on the cream page is the deep green of the home screen.
Color socialOn(Pal p) => p.dark ? socialGold(p) : p.accent;

/// The paper the social screens sit on: the look's own page.
Color socialPaper(Pal p) => p.bg;

/// A card in the social section: the look's own ground in the dark looks, and on
/// the light ones the soft panel the home screen's cards are cut from.
List<Color> socialCard(Pal p) => p.dark
    ? sectionGround(p)
    : const [Color(0xFFE7E8E2), Color(0xFFE4E5E0)];

Color socialEdge(Pal p, [double a = .12]) =>
    p.dark ? p.line(a) : p.accent.withValues(alpha: a * .8);

/// The muted line in the social section, dark enough to read on the cream page.
Color socialMuted(Pal p) => p.dark ? p.dim : const Color(0xFF6C776D);

/// A heading in the look's own gold, when the look has one. The gradient is
/// kept to the few biggest words on a screen; smaller text stays a flat colour
/// so it never goes soft at 11 or 12 points.
Widget goldInk(Widget child, Pal p, {bool on = true, double pad = 0}) {
  final g = p.gold;
  if (g == null || !on) return child;

  Widget mask(Rect Function(Rect) rectOf) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: g,
        ).createShader(rectOf(r)),
        child: child,
      );

  // No padding asked for: the shader box is the text box, as it always was.
  if (pad <= 0) return mask((r) => r);

  // Arabic ink overshoots the text box. A ShaderMask only paints its shader
  // inside the box it was given, so ink outside it keeps the base colour and
  // shows as pale fringes along the tops and the tails of the letters. Give the
  // mask a padded box, keep the gradient on the original text box so the gold
  // ramp is unchanged, and hold the layout at the unpadded size so nothing
  // around the text moves.
  final masked = ShaderMask(
    blendMode: BlendMode.srcIn,
    shaderCallback: (r) => LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: g,
    ).createShader(Rect.fromLTRB(r.left, r.top + pad, r.right, r.bottom - pad)),
    child: Padding(padding: EdgeInsets.symmetric(vertical: pad), child: child),
  );
  return Stack(clipBehavior: Clip.none, children: [
    Opacity(opacity: 0, child: child),
    Positioned(left: 0, top: -pad, child: masked),
  ]);
}

Color _c(int v) => Color(0xFF000000 | v);

final List<Pal> kPalettes = [
  Pal(key: 'emerald', name: t('زمردي وذهبي'), dark: true, bg: _c(0x06120E), surface: _c(0x0E241D), raised: _c(0x123026), text: _c(0xEDF3EF), text2: _c(0xBFD0C8), dim: _c(0x93A99F), accent: _c(0xD8B26A), onAccent: _c(0x1B1305), icon: _c(0xE3C98D)),
  // Deep navy and real gold: the page sits near black so the cards read as
  // layers, the ink is warm ivory rather than blue-white, and the gold carries
  // the whole look. It barely lifts in daylight, so it stays deep at noon.
  Pal(key: 'navy', name: t('كحلي وذهبي'), dark: true, bg: _c(0x04080F), surface: _c(0x0A1220), raised: _c(0x111D30), text: _c(0xF5EFE2), text2: _c(0xD9CCB4), dim: _c(0xA89A80), accent: _c(0xE3B65E), onAccent: _c(0x1B1204), icon: _c(0xF1D392), lift: .35, gold: [Color(0xFFF7DFA6), Color(0xFFC08A2E)]),
  Pal(key: 'violet', name: t('ليلي بنفسجي'), dark: true, bg: _c(0x120D1A), surface: _c(0x1B1426), raised: _c(0x241A33), text: _c(0xF2EAF8), text2: _c(0xD3C7E0), dim: _c(0xB3A3C6), accent: _c(0xE9B7C9), onAccent: _c(0x2A1020), icon: _c(0xEFC6D4)),
  Pal(key: 'charcoal', name: t('فحمي ونحاسي'), dark: true, bg: _c(0x14100E), surface: _c(0x1E1815), raised: _c(0x29201C), text: _c(0xF4EDE8), text2: _c(0xD6C8BE), dim: _c(0xB8A79C), accent: _c(0xD98E5F), onAccent: _c(0x2A1408), icon: _c(0xE2A077)),
  Pal(key: 'ivory', name: t('عاجي وأخضر'), dark: false, bg: _c(0xF7F3EA), surface: _c(0xFEFCF7), raised: _c(0xEFE9DC), text: _c(0x1B2620), text2: _c(0x414C46), dim: _c(0x5B665F), accent: _c(0x245C46), onAccent: _c(0xFBF8F0), icon: _c(0x2C5F4A)),
  Pal(key: 'rose', name: t('وردي فاتح'), dark: false, bg: _c(0xFFF7F6), surface: _c(0xFFFFFF), raised: _c(0xFBE9E7), text: _c(0x2A1417), text2: _c(0x5E363D), dim: _c(0x7A4A52), accent: _c(0xA8385A), onAccent: _c(0xFFF7F6), icon: _c(0xA8385A)),
  Pal(key: 'teal', name: t('فيروزي'), dark: false, bg: _c(0xF4F7F6), surface: _c(0xFDFEFD), raised: _c(0xE9EFED), text: _c(0x1A2422), text2: _c(0x3F4A47), dim: _c(0x59645F), accent: _c(0x2E5F55), onAccent: _c(0xF7FAF9), icon: _c(0x33685C)),
  Pal(key: 'sand', name: t('رملي هادئ'), dark: false, bg: _c(0xF6F1E7), surface: _c(0xFFFDF8), raised: _c(0xEDE6D8), text: _c(0x2A2419), text2: _c(0x4E4636), dim: _c(0x6B6252), accent: _c(0x6B5B3E), onAccent: _c(0xFBF7EE), icon: _c(0x6B5B3E)),
  Pal(key: 'calm', name: t('ليلي هادئ'), dark: true, bg: _c(0x04060E), surface: _c(0x0B1220), raised: _c(0x131D2E), text: _c(0xEEF3FB), text2: _c(0xBAC8DC), dim: _c(0x7D8DA5), accent: _c(0x8FB6E8), onAccent: _c(0x08111F), icon: _c(0xABC8EE)),
  Pal(key: 'mono', name: t('أبيض وأسود'), dark: false, bg: _c(0xFCFCFA), surface: _c(0xFFFFFF), raised: _c(0xF0F0EB), text: _c(0x1C1C1A), text2: _c(0x3E3E3A), dim: _c(0x5C5C57), accent: _c(0x33332F), onAccent: _c(0xFCFCFA), icon: _c(0x3A3A35)),
];

/// The look the app opens in: a calm navy with light-blue hairlines, picked by
/// Ahmed, and the same palette the prayer-times screen wears at night.
final int kDefaultThemeIdx = kPalettes.indexWhere((p) => p.key == 'calm');

ThemeData buildTheme(Pal p) {
  final scheme = p.dark
      ? ColorScheme.dark(primary: p.accent, onPrimary: p.onAccent, surface: p.surface, onSurface: p.text)
      : ColorScheme.light(primary: p.accent, onPrimary: p.onAccent, surface: p.surface, onSurface: p.text);
  return ThemeData(
    useMaterial3: true,
    brightness: p.dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.bg,
    canvasColor: p.bg,
    splashFactory: NoSplash.splashFactory,
    extensions: [p],
    textTheme: Typography.material2021().black.apply(bodyColor: p.text, displayColor: p.text),
    dialogTheme: DialogThemeData(backgroundColor: p.surface),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: p.surface, surfaceTintColor: Colors.transparent),
    snackBarTheme: SnackBarThemeData(backgroundColor: p.raised, contentTextStyle: TextStyle(color: p.text), behavior: SnackBarBehavior.floating),
  );
}

extension PalCtx on BuildContext {
  Pal get p => Theme.of(this).extension<Pal>()!;
}

/// Height of the app's bottom bar, without the phone's own bottom inset. The
/// reading page keeps its last line above it.
const double kAppNavBarHeight = 52;
