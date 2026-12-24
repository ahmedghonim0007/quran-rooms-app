// A preview entrypoint for the small player bar: it draws the bar the app
// itself draws, in one of the app's looks, with nothing else around it, so the
// buttons can be looked at before they go into the phone. Not part of the app:
// `flutter build web --target lib/preview_bar.dart`.
// The look comes from the address: `#/bar/violet`.
import 'package:flutter/material.dart';

import 'qiraat_view.dart';
import 'theme.dart';

void main() {
  final parts =
      Uri.base.fragment.split('/').where((s) => s.isNotEmpty).toList();
  final key = parts.length > 1 ? parts[1] : 'violet';
  final pal = kPalettes.firstWhere((p) => p.key == key,
      orElse: () => kPalettes.first);
  runApp(_BarPreview(pal));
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
