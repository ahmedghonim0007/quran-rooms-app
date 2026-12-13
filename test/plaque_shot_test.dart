import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/hijri_date.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' show HomeDate, Mark, userAvatar;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('home header plaque', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{});
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 23, 15));
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    // The plaque image has to be decoded before the pump, or the frame renders
    // as an empty box.
    final w = int.parse(const String.fromEnvironment('W', defaultValue: '786'));
    final tag = const String.fromEnvironment('TAG', defaultValue: '');
    tester.view.physicalSize = Size(w.toDouble(), 200);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: Builder(builder: (c) {
          final p = c.p;
          return Material(
            color: p.bg,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 26, 16, 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                userAvatar(p, 46),
                const SizedBox(width: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 64),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(i18n.t('أهلاً بيك'), style: TextStyle(fontSize: 11, color: p.text2), maxLines: 1),
                    Text('أحمد', maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
                  ]),
                ),
                const Expanded(child: Center(child: HomeDate())),
                const Mark(size: 42, radius: 14),
              ]),
            ),
          );
        }),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    await tester.runAsync(() async {
      for (final a in ['assets/ui/plaque_left.png', 'assets/ui/plaque_mid.png', 'assets/ui/plaque_right.png', 'assets/mark_dark.png']) {
        await precacheImage(AssetImage(a), tester.element(find.byType(HomeDate)));
      }
    });
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/plaque_home_$w$tag.png').writeAsBytesSync(png!.buffer.asUint8List());
    // The size the date actually lands at, after the fit.
    final box = tester.getSize(find.byType(HomeDate));
    final row = tester.getSize(find.descendant(of: find.byType(HomeDate), matching: find.byType(Row)).first);
    // ignore: avoid_print
    print('SIZE: box=$box natural-row=$row');
    // ignore: avoid_print
    print('DATE: ${DayDate(DateTime(2026, 12, 13)).gregorian} | ${DayDate(DateTime(2026, 12, 13)).hijri}');
  });
}
