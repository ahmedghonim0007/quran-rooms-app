import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/api.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> boot() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  app.prefs = await SharedPreferences.getInstance();
}

Widget wrap(Widget child) => MaterialApp(
      theme: buildTheme(kPalettes[0]),
      home: child,
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('each local reciter (the three at the top of his list) has a download control', (tester) async {
    await boot();
    for (final r in kQurraLocal) {
      await tester.pumpWidget(wrap(app.TrackListPage(title: r.name, sub: r.sub, tracks: r.tracks, unit: 'تلاوة')));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byType(app.DlButton), findsOneWidget, reason: '${r.name} must be downloadable');
    }
  });

  testWidgets('an API reciter page has a download control for its whole moshaf', (tester) async {
    await boot();
    final q = Qari(id: 1, name: 'إبراهيم الأخضر', moshafs: [
      Moshaf(id: 11, name: 'مرتل - 114 سورة', server: 'https://cdn.mp3quran.net/audio/ibrahim-akhdar/r1/', surahs: List<int>.generate(114, (i) => i + 1)),
    ]);
    await tester.pumpWidget(wrap(app.QariPage(qari: q)));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.byType(app.DlButton), findsOneWidget);
  });
}
