import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('reciter bar sits on top of the nav bar', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 73});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    final pal = kPalettes[0];
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(pal),
      home: Scaffold(
        backgroundColor: pal.bg,
        extendBody: true,
        bottomNavigationBar: app.AppNavBar(p: pal, tab: 1, onTap: (_) {}),
        body: const MushafTab(),
      ),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1200)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tapAt(const Offset(196, 300));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final nav = tester.getRect(find.byType(app.AppNavBar));
    final bar = tester.getRect(find.ancestor(of: find.textContaining('القارئ'), matching: find.byType(Container)).first);
    print('RESULT nav top ${nav.top}  bar bottom ${bar.bottom}  gap ${nav.top - bar.bottom}');
    expect(bar.bottom, lessThanOrEqualTo(nav.top + 0.5), reason: 'the bar must not go under the nav bar');
    expect(nav.top - bar.bottom, lessThan(12), reason: 'the bar must sit on the nav bar, not float above it');
  });
}
