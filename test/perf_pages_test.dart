import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhkar.dart';
import 'package:quran_rooms/hadith.dart';
import 'package:quran_rooms/haram_recitations.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/qiraat_view.dart';
import 'package:quran_rooms/tasbih.dart';
import 'package:quran_rooms/main.dart';
import 'package:quran_rooms/prayer_screen.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Time to the first frame and to a settled page for each section, measured in
/// the test harness on the build machine. Anything that waits on the network
/// shows a spinner here, which is the point of the measurement.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final pages = <String, Widget Function()>{
    'الأحاديث': () => HadithLibraryPage(),
    'الأذكار': () => const AdhkarPage(),
    'التسبيح': () => const TasbihPage(),
    'القراءات': () => const QiraatPage(),
    'تلاوات الحرم': () => const HaramRecitationsPage(),
    'مواقيت الصلاة': () => const PrayerTimesPage(),
    'القرآن الصوتي': () => const QuranAudioPage(),
    'الابتهالات': () => const IbtihalPage(),
  };

  testWidgets('open الأحاديث after the art is precached', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (c) {
        for (final a in const <String>[
          'assets/hadith/mosque_dusk.jpg',
          'assets/hadith/card_paper.png',
          'assets/hadith/card_ornament.png',
        ]) {
          precacheImage(AssetImage(a), c);
        }
        return const SizedBox();
      }),
    ));
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
    final sw = Stopwatch()..start();
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes.first),
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      home: Directionality(textDirection: TextDirection.rtl, child: HadithLibraryPage()),
    ));
    // ignore: avoid_print
    print('PERF\tالأحاديث (precached)\tfirst=${sw.elapsedMilliseconds} ms');
  });

  pages.forEach((name, build) {
    testWidgets('open $name', (tester) async {
      i18n.gLang = 'ar';
      SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
      final k = GlobalKey();
      final sw = Stopwatch()..start();
      await tester.pumpWidget(RepaintBoundary(
        key: k,
        child: MaterialApp(
          theme: buildTheme(kPalettes.first),
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          home: Directionality(textDirection: TextDirection.rtl, child: build()),
        ),
      ));
      final first = sw.elapsedMilliseconds;
      var settled = -1;
      try {
        await tester.pumpAndSettle(const Duration(milliseconds: 50),
            EnginePhase.sendSemanticsUpdate, const Duration(seconds: 6));
        settled = sw.elapsedMilliseconds;
      } catch (_) {}
      // ignore: avoid_print
      print('PERF\t$name\tfirst=$first ms\tsettled=${settled < 0 ? 'timeout' : '$settled ms'}');
      // Opening the same page again in the same run tells the two costs apart:
      // the one-time decode of its pictures, and what the page itself builds.
      // The prayer screen owns a one-second clock; pumping it a second time
      // inside one test leaves that timer firing on a disposed page.
      if (name == 'مواقيت الصلاة') return;
      await tester.pumpWidget(const SizedBox());
      final sw2 = Stopwatch()..start();
      try {
        await tester.pumpWidget(RepaintBoundary(
        child: MaterialApp(
          theme: buildTheme(kPalettes.first),
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          home: Directionality(textDirection: TextDirection.rtl, child: build()),
        ),
      ));
      } catch (_) {}
      // ignore: avoid_print
      print('PERF\t$name (second open)\tfirst=${sw2.elapsedMilliseconds} ms');
    });
  });
}
