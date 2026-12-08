// A device measurement of the reading page's turn: the engine's own frame
// timings while the page is swiped, in both directions, on a page never seen
// before and on a page already seen. Nothing here is a unit-test number: this
// runs on a real device image in profile mode.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('page turn cost on a device', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 84});
    app.prefs = await SharedPreferences.getInstance();
    final frames = <FrameTiming>[];
    SchedulerBinding.instance.addTimingsCallback(frames.addAll);

    final pal = kPalettes.firstWhere((p) => p.key == 'ivory');
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(pal),
      builder: (c, w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: const Scaffold(body: MushafTab()),
    ));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    Future<List<FrameTiming>> turn(Offset drag) async {
      frames.clear();
      await tester.drag(find.byType(PageView), drag);
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      return List<FrameTiming>.from(frames);
    }

    double ms(Duration d) => d.inMicroseconds / 1000.0;
    String summary(String label, List<FrameTiming> f) {
      if (f.isEmpty) return '$label n=0';
      final build = f.map((x) => ms(x.buildDuration)).toList()..sort();
      final raster = f.map((x) => ms(x.rasterDuration)).toList()..sort();
      final worstBuild = build.last;
      final worstRaster = raster.last;
      final med = build[build.length ~/ 2];
      return '$label frames=${f.length} '
          'median_build=${med.toStringAsFixed(1)}ms '
          'worst_build=${worstBuild.toStringAsFixed(1)}ms '
          'worst_raster=${worstRaster.toStringAsFixed(1)}ms';
    }

    // forward, to a page never seen
    final first = await turn(const Offset(-320, 0));
    // back, to the page already seen
    final back = await turn(const Offset(320, 0));
    // forward again, the same page as the first turn: seen now
    final again = await turn(const Offset(-320, 0));
    // ignore: avoid_print
    print('TURNDEV ${summary('first_to_unseen', first)}');
    // ignore: avoid_print
    print('TURNDEV ${summary('back_to_seen', back)}');
    // ignore: avoid_print
    print('TURNDEV ${summary('forward_to_seen', again)}');
    File('/tmp/turndev.txt').writeAsStringSync(
      '${summary('first_to_unseen', first)}\n'
      '${summary('back_to_seen', back)}\n'
      '${summary('forward_to_seen', again)}\n',
    );
  });
}
