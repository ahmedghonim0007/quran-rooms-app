import 'package:flutter/material.dart';
import 'i18n.dart';

class Pal extends ThemeExtension<Pal> {
  const Pal({
    required this.key, required this.name, required this.dark, required this.bg,
    required this.surface, required this.raised, required this.text, required this.text2,
    required this.dim, required this.accent, required this.onAccent, required this.icon,
  });
  final String key, name;
  final bool dark;
  final Color bg, surface, raised, text, text2, dim, accent, onAccent, icon;
  @override
  Pal copyWith() => this;
  @override
  Pal lerp(ThemeExtension<Pal>? other, double t) => this;
  Color tint(double a) => accent.withValues(alpha: a);
  Color line([double a = .1]) => (dark ? Colors.white : Colors.black).withValues(alpha: a);
}

Color _c(int v) => Color(0xFF000000 | v);

final List<Pal> kPalettes = [
  Pal(key: 'emerald', name: t('زمردي وذهبي'), dark: true, bg: _c(0x06120E), surface: _c(0x0E241D), raised: _c(0x123026), text: _c(0xEDF3EF), text2: _c(0xBFD0C8), dim: _c(0x93A99F), accent: _c(0xD8B26A), onAccent: _c(0x1B1305), icon: _c(0xE3C98D)),
  Pal(key: 'navy', name: t('كحلي وذهبي'), dark: true, bg: _c(0x070E18), surface: _c(0x0E1826), raised: _c(0x132133), text: _c(0xEAF0F7), text2: _c(0xC2D2E2), dim: _c(0x93A6BB), accent: _c(0xD9C08A), onAccent: _c(0x161006), icon: _c(0xE0C995)),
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
