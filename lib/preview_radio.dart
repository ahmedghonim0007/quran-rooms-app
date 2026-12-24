// A preview entrypoint for the station card: it shows the card and the Ramadan
// round in the emerald look, with nothing else of the app around them, so the
// shape can be looked at before it is built into the phone. Not part of the
// app: `flutter build web --target lib/preview_radio.dart`.
import 'package:flutter/material.dart';

import 'quran_radio.dart';
import 'radio_card_v2.dart';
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
                      child: SizedBox(width: 1080, child: const RadioCardV2()),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 26, 16, 26),
                    children: const [
                      // The card keeps the whole width it had, and the round sits
                      // over its lower left corner: beside it without squeezing
                      // the station's name down to a size nobody reads.
                      SizedBox(
                        height: 226,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              child: RadioCardV2(),
                            ),
                            Positioned(
                              left: -6,
                              bottom: -14,
                              child: RamadanCircle(diameter: 78),
                            ),
                          ],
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
