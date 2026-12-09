import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show AppNavBar;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A scratch render of one mushaf page in each hand, so the page's look and the
/// switch between hands can be looked at at phone size while they are built.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final hand in kMushafHands) {
    testWidgets('mushaf page in ${hand.id}', (tester) async {
      i18n.gLang = 'ar';
      final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
      final rb = File('/tmp/mixed.ttf');
      if (rb.existsSync()) {
        final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(rb.readAsBytesSync())));
        await l.load();
      }
      for (final f in const [
        'assets/fonts/AmiriQuran.ttf',
        'assets/fonts/KFGQPCHafs.otf',
        'assets/fonts/KFGQPCKufi.ttf',
        'assets/fonts/Qahiri-Regular.ttf',
      ]) {
        final b = File(f).readAsBytesSync();
        final fam = f
            .split('/')
            .last
            .replaceAll('assets', '')
            .replaceAll('.ttf', '')
            .replaceAll('.otf', '')
            .replaceAll('AmiriQuran', 'AmiriQuran')
            .replaceAll('KFGQPCHafs', 'KFGQPCHafs')
            .replaceAll('KFGQPCKufi', 'KFGQPCKufi')
            .replaceAll('Qahiri-Regular', 'Qahiri');
        final l = FontLoader(fam)..addFont(Future.value(ByteData.sublistView(b)));
        await l.load();
      }
      await tester.runAsync(() async {
        await QuranText.load();
        await MushafLines.ensure();
      });
      setMushafHand(hand.id);
      SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 106, 'ms_night': true});
      app.prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final pal = kPalettes.firstWhere((p) => p.key == 'ivory');
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal),
          home: Scaffold(
            backgroundColor: pal.bg,
            extendBody: true,
            body: Material(color: Colors.transparent, child: const SafeArea(bottom: false, child: MushafTab())),
            bottomNavigationBar: ValueListenableBuilder<bool>(
              valueListenable: mushafNight,
              builder: (_, n, __) => ColoredBox(
                color: n ? kNightPaper : pal.bg,
                child: AppNavBar(p: n ? nightPaperPal(pal) : pal, tab: 1, onTap: (_) {}),
              ),
            ),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      final png = await tester.runAsync(() async {
        final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 3);
        final b = await img.toByteData(format: ui.ImageByteFormat.png);
        return b!.buffer.asUint8List();
      });
      final out = '/downloads/mushaf_106_${hand.id}.png';
      File(out).writeAsBytesSync(png!);
      // ignore: avoid_print
      print('SHOT $out ${png.length} bytes');
    });
  }
}
