import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/tajweed_data.dart';
import 'package:quran_rooms/tajweed_view.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _frames(WidgetTester tester, [int rounds = 2]) async {
  for (var round = 0; round < rounds; round++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
  }
}

Pal _pal(String key) => kPalettes.firstWhere((p) => p.key == key);

Widget _page(GlobalKey key, Pal p, {Widget home = const TajweedPage()}) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: home,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );


/// Decode every lesson thumbnail into the image cache first: a FileImage decode
/// never finishes inside a plain pump, so the rows would render empty.
Future<void> _warmThumbs(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final c in kTajweedCourses) {
      for (final l in c.lessons) {
        final provider = tajweedImageHook?.call(lessonThumb(l.youtubeId));
        if (provider == null) continue;
        final done = Completer<void>();
        final stream = provider.resolve(ImageConfiguration.empty);
        late ImageStreamListener listener;
        listener = ImageStreamListener(
          (_, __) {
            if (!done.isCompleted) done.complete();
            stream.removeListener(listener);
          },
          onError: (e, st) {
            if (!done.isCompleted) done.complete();
            stream.removeListener(listener);
          },
        );
        stream.addListener(listener);
        await done.future;
      }
    }
  });
}

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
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
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'age': 19, 'gender': 'male', 'country': 'مصر'});
    i18n.gLang = 'ar';
    tajweedPlayerLive = false;
    tajweedQualityHook = const <String>['auto', 'hd1080', 'hd720', 'large', 'medium', 'small'];
    tajweedDone.value = <String>{};
    tajweedImageHook = (url) {
      final f = File('/tmp/thumbs/${url.split('/vi/').last.split('/').first}.jpg');
      return f.existsSync() ? FileImage(f) : null;
    };
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 20, 30));
  });

  for (final k in ['violet', 'sand']) {
    testWidgets('tajweed home: $k', (tester) async {
      tester.view.physicalSize = const Size(1179, 2550);
      tester.view.devicePixelRatio = 3;
      final key = GlobalKey();
      await tester.pumpWidget(_page(key, _pal(k)));
      await _frames(tester);
      await _shot(tester, key, '/downloads/tajweed_home_$k.png');
    });
  }

  test('every lesson has its real YouTube thumbnail on disk', () {
    final missing = <String>[
      for (final c in kTajweedCourses)
        for (final l in c.lessons)
          if (!File('/tmp/thumbs/${l.youtubeId}.jpg').existsSync()) l.youtubeId,
    ];
    expect(missing, isEmpty, reason: 'download hqdefault for these ids into /tmp/thumbs first');
  });

  testWidgets('every course shows its thumbnails', (tester) async {
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    for (var i = 0; i < kTajweedCourses.length; i++) {
      // Unlock up to this course by marking the ones before it finished. The page
      // reloads the list from prefs, so the unlock has to be written there.
      SharedPreferences.setMockInitialValues(<String, Object>{
        'tajweed_done': <String>[for (var j = 0; j < i; j++) kTajweedCourses[j].id],
      });
      tajweedDone.value = <String>{for (var j = 0; j < i; j++) kTajweedCourses[j].id};
      final key = GlobalKey();
      await _warmThumbs(tester);
      await tester.pumpWidget(_page(key, _pal('violet')));
      await _frames(tester);
      await tester.tap(find.text(kTajweedCourses[i].title).first);
      await tester.pump(const Duration(milliseconds: 600));
      await _frames(tester);
      await _shot(tester, key, '/downloads/tajweed_course_${i + 1}_thumbs.png');
    }
    tajweedDone.value = <String>{};
  });

  testWidgets('course list and finish', (tester) async {
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final p = _pal('violet');
    final key = GlobalKey();
    await tester.pumpWidget(_page(key, p));
    await _frames(tester);
    await tester.tap(find.textContaining('تعليم التجويد').first);
    await tester.pump(const Duration(milliseconds: 500));
    await _frames(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await _frames(tester);
    await _shot(tester, key, '/downloads/tajweed_course_list.png');
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await _frames(tester);
    await _shot(tester, key, '/downloads/tajweed_list_top.png');
    await _shot(tester, key, '/downloads/tajweed_lessons.png');
    await tester.tap(find.textContaining('تعلم التجويد بطريقة عملية مبسطة (1)').first);
    await _frames(tester);
    tester.state<NavigatorState>(find.byType(Navigator).first).pop();
    await tester.pump(const Duration(milliseconds: 800));
    await _frames(tester);
    await tester.drag(find.byType(ListView).last, const Offset(0, -600));
    await _frames(tester);
    await tester.tap(find.text('تم الانتهاء من الدورة التعليمية').first);
    await _frames(tester);
    await _shot(tester, key, '/downloads/tajweed_finished.png');
    // Six seconds later the second course opens by itself.
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await _frames(tester);
    await _shot(tester, key, '/downloads/tajweed_unlocked.png');
  });

  testWidgets('lesson page', (tester) async {
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final p = _pal('violet');
    final key = GlobalKey();
    await tester.pumpWidget(_page(key, p));
    await _frames(tester);
    await tester.tap(find.textContaining('تعليم التجويد').first);
    await tester.pump(const Duration(milliseconds: 500));
    await _frames(tester);
    await tester.tap(find.textContaining('تعلم التجويد بطريقة عملية مبسطة (1)').first);
    await _frames(tester);
    await _shot(tester, key, '/downloads/tajweed_lesson.png');
    await tester.tap(find.byIcon(Icons.open_in_full_rounded));
    await _frames(tester);
    tester.view.physicalSize = const Size(2550, 1179);
    await _frames(tester);
    await _shot(tester, key, '/downloads/tajweed_lesson_wide.png');
  });

  testWidgets('flow frames', (tester) async {
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final dir = Directory('/downloads/tajweed_frames')..createSync(recursive: true);
    for (final f in dir.listSync()) {
      f.deleteSync();
    }
    var n = 0;
    final key = GlobalKey();
    Future<void> grab() async {
      await _shot(tester, key, '${dir.path}/f_${n.toString().padLeft(3, '0')}.png');
      n++;
    }

    await tester.pumpWidget(_page(key, _pal('violet')));
    await _frames(tester);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 220));
      await grab();
    }
    await tester.tap(find.textContaining('تعليم التجويد').first);
    await tester.pump(const Duration(milliseconds: 500));
    await _frames(tester);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 220));
      await grab();
    }
    await tester.drag(find.byType(ListView).last, const Offset(0, -620));
    await _frames(tester);
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 220));
      await grab();
    }
    await tester.tap(find.text('تم الانتهاء من الدورة التعليمية').first);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 400));
      await grab();
    }
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    await _frames(tester);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 220));
      await grab();
    }
    // Into a lesson: the player, the quality row.
    await tester.tap(find.textContaining('مخارج الحروف').first);
    await _frames(tester);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 260));
      await grab();
    }
  });
}
