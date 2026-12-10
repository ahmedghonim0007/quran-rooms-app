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
    expect(eps.length, 59);
    expect(eps.first.title, 'جزيرة العرب قبل البعثة');
    expect(eps.first.episode, 'الحلقة ١');
    expect(eps.first.ready, isTrue);
    expect(eps.first.audioUrl, contains('seerah-26.mp3?v='));
    const Map<String, List<Object>> byId = <String, List<Object>>{
    'seerah-26': ['الحلقة ١', 'جزيرة العرب قبل البعثة', 1557950, 'seerah-26.mp3'],
    'seerah-27': ['الحلقة ٢', 'عام الفيل', 881425, 'seerah-27.mp3'],
    'seerah-28': ['الحلقة ٣', 'المولد والنشأة', 650928, 'seerah-28.mp3'],
    'seerah-29': ['الحلقة ٤', 'شبابه ﷺ قبل الزواج', 527654, 'seerah-29.mp3'],
    'seerah-30': ['الحلقة ٥', 'بدء الوحي', 498968, 'seerah-30.mp3'],
    'seerah-31': ['الحلقة ٦', 'الدعوة السرية والجهرية', 461032, 'seerah-31.mp3'],
    'seerah-32': ['الحلقة ٧', 'الأذى والهجرة إلى الحبشة', 473268, 'seerah-32.mp3'],
    'seerah-33': ['الحلقة ٨', 'حصار الشعب', 433544, 'seerah-33.mp3'],
    'seerah-34': ['الحلقة ٩', 'الطائف والإسراء والمعراج', 585682, 'seerah-34.mp3'],
    'seerah-35': ['الحلقة ١٠', 'العقبة والهجرة إلى المدينة', 643818, 'seerah-35.mp3'],
    'seerah-36': ['الحلقة ١١', 'بناء المدينة وبدر', 559022, 'seerah-36.mp3'],
    'seerah-37': ['الحلقة ١٢', 'أُحُد', 560782, 'seerah-37.mp3'],
    'seerah-46': ['الحلقة ١٣', 'مقتل أبي عزة الجمحي ومعاوية بن المغيرة', 489394, 'seerah-46.mp3'],
    'seerah-47': ['الحلقة ١٤', 'مقتل القراء في بئر معونة والرجيع', 717459, 'seerah-47.mp3'],
    'seerah-48': ['الحلقة ١٥', 'إجلاء بني النضير ونزول سورة الحشر', 667099, 'seerah-48.mp3'],
    'seerah-38': ['الحلقة ١٦', 'الخندق والأحزاب', 556292, 'seerah-38.mp3'],
    'seerah-49': ['الحلقة ١٧', 'بني المصطلق والإفك', 997256, 'seerah-49.mp3'],
    'seerah-39': ['الحلقة ١٨', 'الحديبية', 627932, 'seerah-39.mp3'],
    'seerah-40': ['الحلقة ١٩', 'خيبر وعمرة القضاء', 509598, 'seerah-40.mp3'],
    'seerah-52': ['الحلقة ٢٠', 'رسائل الملوك', 617148, 'seerah-52.mp3'],
    'seerah-53': ['الحلقة ٢١', 'مؤتة', 578258, 'seerah-53.mp3'],
    'seerah-41': ['الحلقة ٢٢', 'فتح مكة', 567799, 'seerah-41.mp3'],
    'seerah-54': ['الحلقة ٢٣', 'حنين والطائف', 580378, 'seerah-54.mp3'],
    'seerah-42': ['الحلقة ٢٤', 'تبوك وعام الوفود', 652422, 'seerah-42.mp3'],
    'seerah-43': ['الحلقة ٢٥', 'حجة الوداع', 648728, 'seerah-43.mp3'],
    'seerah-44': ['الحلقة ٢٦', 'الوفاة', 612978, 'seerah-44.mp3'],
    'seerah-45': ['الحلقة ٢٧', 'الخاتمة: من بعده ﷺ', 532328, 'seerah-45.mp3'],
    };
    for (final e in eps) {
      final want = byId[e.id];
      if (want == null) continue;
      expect(e.episode, want[0], reason: e.id);
      expect(e.title, want[1], reason: e.id);
      expect(e.length, Duration(milliseconds: want[2] as int), reason: e.id);
      expect(e.audioUrl, contains('${want[3]}?v='), reason: e.id);
    }
    // The prophets' series rides behind the seerah, in number order, each
    // row carrying its own prophet so the cover resolves.
    final anbiya = eps.where((e) => e.id.startsWith('anbiya-')).toList();
    expect(anbiya.length, greaterThan(1));
    for (var i = 1; i < anbiya.length; i++) {
      expect(anbiya[i].number > anbiya[i - 1].number, isTrue, reason: anbiya[i].id);
    }
    expect(anbiya.first.id, 'anbiya-adam');
    expect(anbiya.firstWhere((e) => e.id == 'anbiya-01').prophets.first, 'إدريس');
    expect(anbiya.skip(1).every((e) => e.recitations.isNotEmpty), isTrue);
    expect(eps.last.ready, isTrue);

    // The recitation slots ride with the manifest, and each file carries the
    // md5 it has on the tag, so a swapped recording is noticed.
    final slots = eps.fold<int>(0, (n, e) => n + e.recitations.length);
    expect(slots, 236);
    expect(eps.first.recitations.first.surah, 16);
    expect(eps.first.recitations.first.startMs, 48984);
    expect(eps.first.recitations.first.endMs, 95264);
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
