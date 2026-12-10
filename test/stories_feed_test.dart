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
    // Nineteen seerah episodes, numbered from one for him, and Adam's pilot
    // in his own list at the end.
    expect(eps.length, 20);
    expect(eps.first.title, 'جزيرة العرب قبل البعثة');
    expect(eps.first.episode, 'الحلقة ١');
    expect(eps.first.ready, isTrue);
    expect(eps.first.audioUrl.endsWith('seerah-26.mp3'), isTrue);
    expect(eps[6].title, 'المقاطعة والحبشة وإسلام عمر');
    expect(eps[6].length, const Duration(milliseconds: 1226281));
    expect(eps[8].episode, 'الحلقة ٩');
    expect(eps[9].episode, 'الحلقة ١٠');
    expect(eps[9].title, 'الهجرة');
    expect(eps[9].length, const Duration(milliseconds: 1034086));
    expect(eps[10].episode, 'الحلقة ١١');
    expect(eps[10].title, 'أبو أيوب والمسجد');
    expect(eps[10].length, const Duration(milliseconds: 655124));
    expect(eps[16].episode, 'الحلقة ١٧');
    expect(eps[16].title, 'يوم الفرقان');
    expect(eps[17].episode, 'الحلقة ١٨');
    expect(eps[17].title, 'أحد');
    expect(eps[17].length, const Duration(milliseconds: 777127));
    expect(eps[17].audioUrl.endsWith('seerah-44.mp3'), isTrue);
    expect(eps[18].episode, 'الحلقة ١٩');
    expect(eps[18].title, 'حمراء الأسد');
    expect(eps[18].length, const Duration(milliseconds: 558799));
    expect(eps.last.title, 'آدم عليه السلام');
    expect(eps.last.ready, isTrue);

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
    // The list opens on الحلقة ١ and runs down the numbers, the way he asked.
    expect(find.text('جزيرة العرب قبل البعثة'), findsWidgets);
    expect(find.text('عام الفيل'), findsWidgets);
    expect(find.text('أبو أيوب والمسجد'), findsNothing);
    expect(find.text('يوم الفرقان'), findsNothing);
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
