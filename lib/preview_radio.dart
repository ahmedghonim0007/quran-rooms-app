// A preview entrypoint for the station card: it draws the card the app itself
// draws, in the emerald look, with nothing else of the app around it, so the
// shape can be looked at before it is built into the phone. Not part of the
// app: `flutter build web --target lib/preview_radio.dart`.
import 'package:flutter/material.dart';

import 'quran_radio.dart';
import 'ramadan_circle.dart';
import 'theme.dart';

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
  runApp(_Preview(pal));
}

class _Preview extends StatelessWidget {
  const _Preview(this.pal);

  final Pal pal;

  @override
  Widget build(BuildContext context) {
    final only = Uri.base.fragment == '/card';
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: pal.bg,
          body: SafeArea(
            child: only
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: SizedBox(width: 1080, child: const QuranRadioCard()),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(bottom: 26),
                    children: [
                      // The home page's own block: the card at the full width,
                      // with the round over its lower left corner.
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                        child: LayoutBuilder(
                          builder: (context, box) {
                            final h = box.maxWidth * 670 / 1296;
                            return SizedBox(
                              height: h + 46,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    top: 0,
                                    child: const QuranRadioCard(),
                                  ),
                                  const Positioned(
                                    left: -6,
                                    bottom: 0,
                                    child: RamadanCircle(diameter: 78),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
