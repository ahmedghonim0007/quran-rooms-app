import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/call_page.dart';
import 'package:quran_rooms/calls_net.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/theme.dart';

/// مكالمة: the room screen as it is drawn, in the app's day and night.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final key = GlobalKey();

  Future<void> fonts() async {
    final cairo = File('assets/fonts/Cairo-var.ttf');
    if (cairo.existsSync()) {
      final l = FontLoader('Cairo')
        ..addFont(Future.value(ByteData.sublistView(cairo.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  }

  Future<void> shoot(WidgetTester tester, String palKey, String file) async {
    i18n.gLang = 'ar';
    await fonts();
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == palKey);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal).copyWith(
          textTheme: buildTheme(pal).textTheme.apply(fontFamily: 'Cairo'),
        ),
        home: const CallPage(
          roomId: 'demo',
          kind: CallKind.video,
          title: 'أصحاب الحلقة',
          isOwner: true,
          preview: true,
          previewNames: ['أنت', 'محمود', 'يوسف', 'خالد'],
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 30));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File(file).writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('the call screen in day and night', (tester) async {
    await shoot(tester, 'calm', '/downloads/call_day.png');
    await shoot(tester, 'ivory', '/downloads/call_light.png');
    expect(find.text('أصحاب الحلقة'), findsOneWidget);
  });
}
