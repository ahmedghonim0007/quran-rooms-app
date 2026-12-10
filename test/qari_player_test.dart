import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/api.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Choosing a reciter and then a surah has to land in the player: the bar must
/// carry that surah and that reciter, not whatever it was showing before.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // No audio engine in a widget test: the channel answers instead of throwing.
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.ryanheise.just_audio.methods'),
    (call) async => <String, dynamic>{},
  );
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('com.ryanheise.just_audio.events'),
    (call) async => null,
  );

  testWidgets('a surah tap puts that surah and that reciter in the player', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final pal = kPalettes.firstWhere((p) => p.key == 'emerald');
    final qari = Qari(id: 7, name: 'مشاري العفاسي', moshafs: <Moshaf>[
      Moshaf(
        id: 70,
        name: 'مرتل',
        server: 'https://cdn.mp3quran.net/audio/afs/',
        surahs: List<int>.generate(114, (i) => i + 1),
      ),
    ]);
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pal),
      home: app.QariPage(qari: qari),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ));
    await tester.pump(const Duration(milliseconds: 200));

    expect(app.audio.track, isNull);

    await tester.tap(find.text('سورة آل عمران').first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));

    expect(app.audio.track, isNotNull);
    expect(app.audio.track!.title, 'سورة آل عمران');
    expect(app.audio.track!.sub, 'مشاري العفاسي');
    expect(app.audio.qi, 2);
    expect(app.audio.tracks.length, 114);
    // A queue played one track at a time is never left speaking for a playlist.
    expect(app.audio.continuous, isFalse);

    // And another surah after it lands just as plainly.
    await tester.tap(find.text('سورة النساء').first, warnIfMissed: false);
    await tester.pump(const Duration(milliseconds: 300));
    expect(app.audio.track!.title, 'سورة النساء');
    expect(app.audio.qi, 3);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
