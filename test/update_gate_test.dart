import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/update_card.dart';
import 'package:quran_rooms/update_engine.dart';
import 'package:quran_rooms/update_host.dart';

/// The flow Ahmed set: the home page opens first, always. The card only ever
/// comes up over it, and only when there really is a newer version. Nothing
/// waits, nothing spins, and no screen ever blames his connection.
class _FakeEngine extends UpdateEngine {
  _FakeEngine(this.answer);
  final Future<UpdateInfo?> Function() answer;

  @override
  Future<UpdateInfo?> check() => answer();
}

UpdateInfo _newer() => const UpdateInfo(
      version: '1.0.221',
      versionCode: 2221,
      size: 130442165,
      sha256: 'x',
      apkUrl: 'https://example.invalid/a.apk',
      notes: <String>['شيء جديد'],
      patches: <String, PatchInfo>{},
    );

Widget _app(UpdateEngine engine) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'violet')),
      locale: const Locale('ar'),
      home: UpdateHost(
        engine: engine,
        child: const Scaffold(body: Center(child: Text('HOME'))),
      ),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    i18n.gLang = 'ar';
    UpdateHost.enabled = true;
    PackageInfo.setMockInitialValues(
      appName: 'سكون',
      packageName: 'com.quranrooms.app',
      version: '1.0.220',
      buildNumber: '2220',
      buildSignature: '',
    );
  });

  testWidgets('the home page is the very first frame', (tester) async {
    final never = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => never.future)));
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(UpdateCard), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing, reason: 'nothing spins');
    never.complete(null);
    await tester.pump(const Duration(seconds: 13));
  });

  testWidgets('current version: home stays, and no card ever appears', (tester) async {
    await tester.pumpWidget(_app(_FakeEngine(() async => null)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('HOME'), findsOneWidget);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(UpdateCard), findsNothing);
    }
    expect(find.textContaining('تعذّر'), findsNothing);
    expect(find.textContaining('حاول مرة'), findsNothing);
  });

  testWidgets('a real update: home first, then the card over it', (tester) async {
    final late = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => late.future)));
    expect(find.text('HOME'), findsOneWidget, reason: 'the home was there before the answer');
    expect(find.byType(UpdateCard), findsNothing);
    late.complete(_newer());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(UpdateCard), findsOneWidget);
    expect(find.text('HOME'), findsOneWidget, reason: 'the home stays behind the card');
  });

  testWidgets('a slow answer still raises the card when it lands', (tester) async {
    final late = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => late.future)));
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(UpdateCard), findsNothing);
    late.complete(_newer());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(UpdateCard), findsOneWidget);
  });

  testWidgets('a failing check leaves him in the app, with no error text', (tester) async {
    await tester.pumpWidget(_app(_FakeEngine(() async => throw Exception('offline'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(UpdateCard), findsNothing);
    expect(find.textContaining('تعذّر الاتصال'), findsNothing);
    expect(find.textContaining('مشكلة'), findsNothing);
  });

  testWidgets('nothing is laid over the home while the check is still running', (tester) async {
    final never = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => never.future)));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('HOME'), findsOneWidget);
      expect(find.byType(UpdateCard), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    }
    never.complete(null);
    await tester.pump(const Duration(seconds: 13));
  });
}
