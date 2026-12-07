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
  Pal(key: 'ivory', name: t('عاجي وأخضر'), dark: false, bg: _c(0xFAF6EE), surface: _c(0xFFFFFF), raised: _c(0xF3EDE1), text: _c(0x14231C), text2: _c(0x3A4F45), dim: _c(0x4E6157), accent: _c(0x14543C), onAccent: _c(0xF7F1E4), icon: _c(0x14543C)),
  Pal(key: 'rose', name: t('وردي فاتح'), dark: false, bg: _c(0xFFF7F6), surface: _c(0xFFFFFF), raised: _c(0xFBE9E7), text: _c(0x2A1417), text2: _c(0x5E363D), dim: _c(0x7A4A52), accent: _c(0xA8385A), onAccent: _c(0xFFF7F6), icon: _c(0xA8385A)),
  Pal(key: 'teal', name: t('فيروزي'), dark: false, bg: _c(0xF2FAF8), surface: _c(0xFFFFFF), raised: _c(0xE6F3EF), text: _c(0x0D2622), text2: _c(0x33544B), dim: _c(0x46685F), accent: _c(0x0F6B5C), onAccent: _c(0xF3FAF8), icon: _c(0x0F6B5C)),
  Pal(key: 'mono', name: t('أبيض وأسود'), dark: false, bg: _c(0xFFFFFF), surface: _c(0xF7F7F4), raised: _c(0xEDEDE8), text: _c(0x0C0C0C), text2: _c(0x3A3A3A), dim: _c(0x5E5E5E), accent: _c(0x111111), onAccent: _c(0xFFFFFF), icon: _c(0x1A1A1A)),
];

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
