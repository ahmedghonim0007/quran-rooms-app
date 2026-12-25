// A preview entrypoint for the qibla tile and page: it draws the home grid's
// tiles and the qibla page itself, in one of the app's looks, so both can be
// looked at before they go into the phone. Not part of the app:
// `flutter build web --target lib/preview_qibla.dart`.
// The look and the screen come from the address: `#/home/violet`, `#/qibla/ivory`.
import 'package:flutter/material.dart';

import 'i18n.dart';
import 'icon3d.dart';
import 'qibla_page.dart';
import 'theme.dart';

void main() {
  final parts =
      Uri.base.fragment.split('/').where((s) => s.isNotEmpty).toList();
  final screen = parts.isNotEmpty ? parts.first : 'home';
  final key = parts.length > 1 ? parts[1] : 'violet';
  final pal = kPalettes.firstWhere((p) => p.key == key,
      orElse: () => kPalettes.first);
  final third = parts.length > 2 ? parts[2] : '';
  runApp(screen == 'qibla'
      ? _QiblaPreview(pal, aligned: third == 'aligned', noSensor: third == 'nosensor')
      : _HomePreview(pal));
}

Widget _frame(Pal pal, Widget child) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(backgroundColor: pal.bg, body: SafeArea(child: child)),
      ),
    );

/// The home grid around the new tile, with the real tile and the real icons.
class _HomePreview extends StatelessWidget {
  const _HomePreview(this.pal);
  final Pal pal;

  @override
  Widget build(BuildContext context) {
    final art = ((MediaQuery.sizeOf(context).width - 56) / 4 - 6).clamp(58.0, 104.0);
    Widget row(List<Widget> tiles) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < tiles.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              tiles[i],
            ],
          ]),
        );
    Widget tile(String icon, String label, {int lines = 2, String? sub}) =>
        _tile(pal, icon3d(icon, art, pal), t(label), lines, sub);
    return _frame(
      pal,
      ListView(
        padding: const EdgeInsets.only(top: 18, bottom: 20),
        children: [
          row([
            tile('clock', 'مواقيت الصلاة'),
            tile('qibla', 'القبلة'),
            tile('ibtihal', 'الابتهالات'),
            tile('headphones', 'القرآن الصوتي'),
          ]),
          row([
            tile('crescent', 'قائمة الأذكار'),
            tile('adhkar', 'قصص الأنبياء', sub: 'كأنك معهم'),
            tile('kaaba', 'تلاوات الحرم'),
            tile('tajweed', 'تعليم التجويد ومخارج الحروف', lines: 3),
          ]),
          row([
            tile('qiraat', 'القراءات العشر'),
            tile('hadith', 'الأحاديث'),
            tile('store', 'متجر'),
            tile('reels', 'التحديات'),
          ]),
          row([
            tile('misbaha', 'التسبيح'),
            const Expanded(child: SizedBox()),
            const Expanded(child: SizedBox()),
            const Expanded(child: SizedBox()),
          ]),
        ],
      ),
    );
  }
}

/// The qibla page with a known place and heading, so the dial has something to
/// show in a screenshot.
class _QiblaPreview extends StatelessWidget {
  const _QiblaPreview(this.pal, {this.aligned = false, this.noSensor = false});
  final Pal pal;
  final bool aligned;
  final bool noSensor;

  @override
  Widget build(BuildContext context) => _frame(
        pal,
        QiblaPage(
          previewLat: 30.0444,
          previewLon: 31.2357,
          previewHeading: noSensor ? null : (aligned ? 135 : 130),
          previewNoSensor: noSensor,
          previewPlace: 'القاهرة، مصر',
        ),
      );
}

/// The home tile, copied from the app's own so the preview shows the same
/// picture-over-word shape, at the same sizes.
Widget _tile(Pal p, Widget art, String label, int lines, String? sub) => Expanded(
      child: InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: art),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: lines,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                height: 1.5,
                color: p.text,
              ),
            ),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(
                sub,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.text2),
              ),
            ],
          ],
        ),
      ),
    );
