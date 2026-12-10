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
    // Twenty-four seerah episodes, numbered from one for him, and Adam's pilot
    // in his own list at the end.
    expect(eps.length, 27);
    expect(eps.first.title, 'جزيرة العرب قبل البعثة');
    expect(eps.first.episode, 'الحلقة ١');
    expect(eps.first.ready, isTrue);
    expect(eps.first.audioUrl, contains('seerah-26.mp3?v='));
    expect(eps[6].title, 'الأذى والهجرة إلى الحبشة');
    expect(eps[6].length, const Duration(milliseconds: 473268));
    expect(eps[7].title, 'حصار الشعب');
    expect(eps[7].length, const Duration(milliseconds: 433544));
    expect(eps[9].episode, 'الحلقة ٩');
    expect(eps[10].episode, 'الحلقة ١٠');
    expect(eps[10].title, 'الهجرة');
    expect(eps[10].length, const Duration(milliseconds: 1030354));
    expect(eps[11].episode, 'الحلقة ١١');
    expect(eps[11].title, 'أبو أيوب والمسجد');
    expect(eps[11].length, const Duration(milliseconds: 652632));
    expect(eps[17].episode, 'الحلقة ١٧');
    expect(eps[17].title, 'يوم الفرقان');
    expect(eps[18].episode, 'الحلقة ١٨');
    expect(eps[18].title, 'أحد');
    expect(eps[18].length, const Duration(milliseconds: 762919));
    expect(eps[18].audioUrl, contains('seerah-44.mp3?v='));
    expect(eps[19].episode, 'الحلقة ١٩');
    expect(eps[19].title, 'حمراء الأسد');
    expect(eps[19].length, const Duration(milliseconds: 548803));
    // The list is by number, so Adam's pilot (100) closes it.
    expect(eps[20].episode, 'الحلقة ٢٠');
    expect(eps[21].episode, 'الحلقة ٢١');
    expect(eps[21].title, 'مقتل القراء في بئر معونة والرجيع');
    expect(eps[22].episode, 'الحلقة ٢٢');
    expect(eps[22].title, 'إجلاء بني النضير ونزول سورة الحشر');
    expect(eps[22].length, const Duration(milliseconds: 667099));
    expect(eps[22].audioUrl, contains('seerah-48.mp3?v='));
    expect(eps[22].recitations.length, 3);
    expect(eps[23].episode, 'الحلقة ٢٣');
    expect(eps[23].title, 'بني المصطلق والإفك');
    expect(eps[23].emblem, 'الإفك');
    expect(eps[23].length, const Duration(milliseconds: 997256));
    expect(eps[23].audioUrl, contains('seerah-49.mp3?v='));
    expect(eps[23].recitations.length, 3);
    expect(eps[24].episode, 'الحلقة ٢٤');
    expect(eps[24].title, 'الحديبية وبيعة الرضوان');
    expect(eps[24].length, const Duration(milliseconds: 787972));
    expect(eps[24].audioUrl, contains('seerah-50.mp3?v='));
    expect(eps[24].recitations.length, 3);
    expect(eps.last.title, 'آدم عليه السلام');
    expect(eps.last.ready, isTrue);

    // The recitation slots ride with the manifest, and each file carries the
    // md5 it has on the tag, so a swapped recording is noticed.
    final slots = eps.fold<int>(0, (n, e) => n + e.recitations.length);
    expect(slots, 68);
    expect(eps.first.recitations.first.surah, 16);
    expect(eps.first.recitations.first.startMs, 48984);
    expect(eps.first.recitations.first.endMs, 95264);
    expect(eps.last.recitations.length, 5);
    for (final e in eps) {
      expect(e.audioMd5.length, 32, reason: e.id);
      // The hash rides in the address, so a re-master cannot be answered
      // from a copy the network already holds under the old name.
      if (e.ready) {
        expect(e.audioUrl.endsWith('?v=${e.audioMd5.substring(0, 8)}'), isTrue,
            reason: e.id);
        // The same file on the mirror, under the same version, so a play can
        // move to it without losing the cache-buster.
        expect(e.audioMirror, contains('/stories-audio/'),
            reason: e.id);
        expect(e.audioMirror.split('/').last.split('?').first,
            e.audioUrl.split('/').last.split('?').first,
            reason: e.id);
        expect(e.audioMirror.endsWith('?v=${e.audioMd5.substring(0, 8)}'), isTrue,
            reason: e.id);
        expect(
            StoryFeed.sameAudio(e.audioUrl,
                e.audioUrl.substring(0, e.audioUrl.indexOf('?'))),
            isTrue,
            reason: e.id);
        expect(StoryFeed.sameAudio(e.audioUrl, 'https://example.com/other.mp3'),
            isFalse,
            reason: e.id);
      }
      for (final r in e.recitations) {
        expect(r.startMs < r.endMs, isTrue, reason: e.id);
        expect(r.endMs <= e.durationMs, isTrue, reason: e.id);
        expect(r.ayahFrom <= r.ayahTo, isTrue, reason: e.id);
      }
    }

    // An episode with no cut map still knows where its ayahs are: the manifest
    // slots stand in, in order, and each one names the ayahs it covers.
    final script = await tester.runAsync(() => StoryScript.load(eps.first));
    expect(script!.segments, isEmpty);
    expect(script.recitations.length, 10);
    expect(script.all.length, 10);
    final at = script.at(const Duration(milliseconds: 60000));
    expect(at?.isAyah, isTrue);
    expect(at?.surah, 16);
    expect(at?.ayahFrom, 80);
    expect(at?.voiceEnd, const Duration(milliseconds: 95264));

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
