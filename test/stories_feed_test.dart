import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/stories.dart';
import 'package:quran_rooms/stories_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The list reads the manifest, not the code: every episode in the file is a
/// row, with its number, title and length.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final e in {
      'Roboto': '/tmp/mixed.ttf',
      'MaterialIcons': 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
      'AmiriQuran': 'assets/fonts/AmiriQuran.ttf',
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('the manifest drives the list', (tester) async {
    i18n.gLang = 'ar';
    await tester.runAsync(() async {
      await StoryFeed.load();
    });
    final eps = StoryFeed.episodes.value;
    expect(eps.length, 5);
    expect(eps.first.title, 'المولد والنشأة');
    expect(eps.first.ready, isTrue);
    expect(eps.first.audioUrl.endsWith('anbiya-01.mp3'), isTrue);
    expect(eps[3].title, 'المقاطعة والحبشة وإسلام عمر');
    expect(eps[3].length, const Duration(milliseconds: 1539785));

    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: const StoryListPage(autoPlay: false),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    expect(find.text('المولد والنشأة'), findsOneWidget);
    expect(find.text('عام الحزن والطائف والإسراء والمعراج'), findsOneWidget);
    if (Directory('/downloads').existsSync()) {
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/stories_list.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  }, timeout: const Timeout(Duration(seconds: 90)));
}
