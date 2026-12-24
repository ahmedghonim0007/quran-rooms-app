// A preview entrypoint for the small player bar: it draws the bar the app
// itself draws, in one of the app's looks, with nothing else around it, so the
// buttons can be looked at before they go into the phone. Not part of the app:
// `flutter build web --target lib/preview_bar.dart`.
// The look comes from the address: `#/bar/violet`.
import 'package:flutter/material.dart';

import 'add_video_sheet.dart';
import 'app_nav_bar.dart';
import 'qiraat_view.dart';
import 'theme.dart';

void main() {
  final parts =
      Uri.base.fragment.split('/').where((s) => s.isNotEmpty).toList();
  final nav = parts.isNotEmpty && parts.first == 'nav';
  final add = parts.isNotEmpty && parts.first == 'add';
  final key = parts.length > 1 ? parts[1] : 'violet';
  final pal = kPalettes.firstWhere((p) => p.key == key,
      orElse: () => kPalettes.first);
  runApp(add
      ? _AddPreview(pal)
      : nav
          ? _NavPreview(pal)
          : _BarPreview(pal));
}

class _BarPreview extends StatelessWidget {
  const _BarPreview(this.pal);

  final Pal pal;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: pal.bg,
          body: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                QiraatBar(
                  title: 'آل عمران',
                  sub: 'أحمد خضر الطرابلسي',
                  at: const Duration(minutes: 34, seconds: 6),
                  total: const Duration(hours: 1, minutes: 35, seconds: 17),
                  playing: true,
                  onImage: () {},
                  onToggle: () {},
                  onSeek: (_) {},
                  shuffle: true,
                  repeat: false,
                  repeatAll: false,
                  onShuffle: () {},
                  onRepeat: () {},
                  onClose: () {},
                ),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// الشريط السفلي وحده: الأيقونات وزر الإضافة اللي في النص.
class _NavPreview extends StatelessWidget {
  const _NavPreview(this.pal);

  final Pal pal;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: pal.bg,
          body: const SizedBox.expand(),
          bottomNavigationBar: AppNavBar(
            p: pal,
            tab: 0,
            onTap: (_) {},
            onAdd: () {},
          ),
        ),
      ),
    );
  }
}

/// ورقة الإضافة زي ما بتطلع من فوق الشريط.
class _AddPreview extends StatelessWidget {
  const _AddPreview(this.pal);

  final Pal pal;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: pal.bg,
          body: Stack(
            children: [
              Positioned.fill(
                child: ColoredBox(color: Colors.black.withValues(alpha: .42)),
              ),
              const Positioned(left: 0, right: 0, bottom: 0, child: AddVideoSheet()),
            ],
          ),
        ),
      ),
    );
  }
}
