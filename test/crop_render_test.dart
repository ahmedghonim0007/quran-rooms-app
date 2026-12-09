import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The crop page before and after the gesture fix, at phone size, with the
/// same one-finger drag applied to both: the old layout cannot move at rest,
/// the new one follows the finger.
const String _photo = '/downloads/crop_test_photo.png';

Widget _oldBox() => SizedBox(
      width: 280,
      height: 280,
      child: InteractiveViewer(
        minScale: 1,
        maxScale: 4,
        clipBehavior: Clip.hardEdge,
        child: Image.file(File(_photo), width: 280, height: 280, fit: BoxFit.cover),
      ),
    );

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  testWidgets('crop page: before and after, same drag', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1080, 2500);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.runAsync(() async {
      final bytes = File(_photo).readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final provider = FileImage(File(_photo));
      PaintingBinding.instance.imageCache.putIfAbsent(
        provider,
        () => OneFrameImageStreamCompleter(Future<ImageInfo>.value(ImageInfo(image: frame.image))),
      );
    });
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[0]),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Material(
            color: const Color(0xFF6E7B86),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Padding(padding: EdgeInsets.all(6), child: Text('قبل — السحب لا يحرّك', style: TextStyle(fontSize: 12, color: Colors.white))),
              _oldBox(),
              const SizedBox(height: 10),
              const Padding(padding: EdgeInsets.all(6), child: Text('بعد — السحب يحرّك', style: TextStyle(fontSize: 12, color: Colors.white))),
              SizedBox(width: 372, height: 430, child: const app.PhotoCropPage(path: _photo, aspect: 1200 / 1600)),
            ]),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    final ivBefore = tester.widgetList<InteractiveViewer>(find.byType(InteractiveViewer)).last;
    final y0 = ivBefore.transformationController!.value.getTranslation().y;
    // ignore: avoid_print
    print('before-drag translation: $y0');
    // The same drag on both: a finger pulling the picture down, which is how a
    // head near the top of the photo is brought into the circle.
    for (final v in <Finder>[find.byType(InteractiveViewer).first, find.byType(InteractiveViewer).last]) {
      final g = await tester.startGesture(tester.getCenter(v));
      await tester.pump(const Duration(milliseconds: 20));
      await g.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 20));
      await g.moveBy(const Offset(0, 60));
      await tester.pump(const Duration(milliseconds: 20));
      await g.up();
      await tester.pump(const Duration(milliseconds: 60));
    }
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    // What the page really did with the finger, not just what it looks like.
    final iv = tester.widgetList<InteractiveViewer>(find.byType(InteractiveViewer)).last;
    final y1 = iv.transformationController!.value.getTranslation().y;
    // ignore: avoid_print
    print('after-drag translation: $y1');
    expect(y1, isNot(equals(y0)), reason: 'the picture followed the finger');
    expect(y1, lessThanOrEqualTo(0.5), reason: 'the picture never leaves a gap at the top');
    // The old page: the same finger, and the picture has not moved at all.
    final oldIv = tester.widgetList<InteractiveViewer>(find.byType(InteractiveViewer)).first;
    expect(oldIv.transformationController?.value.getTranslation().y ?? 0, 0);
    await _shot(tester, key, '/downloads/crop_before_after.png');
  });
}
