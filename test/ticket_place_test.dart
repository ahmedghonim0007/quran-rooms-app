import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/call_cards.dart';
import 'package:quran_rooms/challenges_page.dart';
import 'package:quran_rooms/coins_pill.dart';
import 'package:quran_rooms/helps.dart';
import 'package:quran_rooms/helps_store_page.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/ui_sound.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    await (FontLoader(e.key)..addFont(
          Future.value(ByteData.sublistView(File(e.value).readAsBytesSync())),
        ))
        .load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync()))))
        .load();
  }
}

Widget _app(Widget home, Pal pal) {
  final b = buildTheme(pal);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo')),
    locale: const Locale('ar'),
    home: home,
    builder: (c, w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
  );
}

Future<void> _open(WidgetTester tester, Widget home, Pal pal) async {
  tester.view.physicalSize = const Size(360 * 3, 1400 * 3);
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(_app(home, pal));
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'quiz_score': 1290,
      'coins_balance': 1290,
      'helps_owned': 'ticket:1,double:2,fifty:2,time:3,skip:1',
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    UiSound.i.mute = true;
    coinBalance.value = 1290;
    loadHelps(app.prefs);
  });

  // The ticket has one home: the store on the home screen, with the cards.
  testWidgets('the home store sells the ticket', (tester) async {
    callCards.value = <OwnedCard>[];
    await _open(
      tester,
      MainStorePage(
        poolOverride: CardPoolState(
          left: 4000,
          total: 5000,
          renewsAt: DateTime(2027, 1, 1),
        ),
      ),
      pal,
    );
    expect(find.text('تذكرة المسابقة الكبيرة'), findsOneWidget);
    expect(find.text('كروت المكالمات'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // التحديات sells the four round helps and nothing else.
  testWidgets('the helps store has no ticket', (tester) async {
    await _open(tester, const HelpsStorePage(), pal);
    expect(find.text('تذكرة المسابقة الكبيرة'), findsNothing);
    expect(find.text('المضاعف'), findsNothing);
    for (final h in kRoundHelps) {
      expect(find.text(h.name), findsOneWidget, reason: h.id);
    }
    expect(kRoundHelps.length, 4);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The pill that opens it is called المساعدات, so there is only one store in
  // the app, and that one is on the home screen.
  testWidgets('the challenges pill says المساعدات', (tester) async {
    await _open(tester, const ChallengesPage(), pal);
    expect(find.text('المساعدات'), findsOneWidget);
    expect(find.text('المتجر'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
