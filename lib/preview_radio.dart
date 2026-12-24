// A preview entrypoint for the station card: it draws the card the app itself
// draws, in one of the app's looks, with nothing else of the app around it, so
// the shape and the colours can be looked at before they are built into the
// phone. Not part of the app: `flutter build web --target lib/preview_radio.dart`.
// The look comes from the address: `#/card/violet` or `#/home/ivory`.
import 'package:flutter/material.dart';

import 'quran_radio.dart';
import 'ramadan_circle.dart';
import 'theme.dart';

void main() {
  final parts =
      Uri.base.fragment.split('/').where((s) => s.isNotEmpty).toList();
  final card = parts.isNotEmpty && parts.first == 'card';
  final playing = parts.contains('play');
  final key = parts.length > 1 ? parts[1] : 'emerald';
  final pal = kPalettes.firstWhere((p) => p.key == key,
      orElse: () => kPalettes.first);
  runApp(_Preview(pal, card: card, playing: playing));
}

class _Preview extends StatelessWidget {
  const _Preview(this.pal, {required this.card, this.playing = false});

  final Pal pal;
  final bool card;
  final bool playing;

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
            child: card
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: SizedBox(
                        width: 1080,
                        child: QuranRadioCard(
                          isPlaying: playing ? () => true : null,
                          resolve: playing
                              ? () async => 'https://node.example.test/live'
                              : null,
                        ),
                      ),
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
