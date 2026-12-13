import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/update_card.dart';
import 'package:quran_rooms/update_engine.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/update_host.dart';

/// The rule Ahmed set: the check may never hold him. Up to date, no network, a
/// hanging request, or our own server down - the app opens either way, and only
/// a real update stops him.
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
    UpdateHost.checkTimeout = const Duration(milliseconds: 2500);
    PackageInfo.setMockInitialValues(
      appName: 'سكون',
      packageName: 'com.quranrooms.app',
      version: '1.0.220',
      buildNumber: '2220',
      buildSignature: '',
    );
  });

  testWidgets('up to date: straight to the home page, no card, no error', (tester) async {
    await tester.pumpWidget(_app(_FakeEngine(() async => null)));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(UpdateCard), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    expect(find.byType(UpdateCard), findsNothing, reason: 'never a card for nothing');
  });

  testWidgets('a real update stops him on the card, and the home never shows', (tester) async {
    await tester.pumpWidget(_app(_FakeEngine(() async => _newer())));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('HOME'), findsNothing);
    }
    expect(find.byType(UpdateCard), findsOneWidget);
  });

  testWidgets('a hanging request opens the app at the cap, with no card', (tester) async {
    final never = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => never.future)));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('HOME'), findsNothing, reason: 'still inside the cap');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(UpdateCard), findsNothing);
    never.complete(null);
    await tester.pump(const Duration(seconds: 13));
  });

  testWidgets('a failing request opens the app, and never accuses his connection', (tester) async {
    await tester.pumpWidget(_app(_FakeEngine(() async => throw Exception('offline'))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('HOME'), findsOneWidget);
    expect(find.textContaining('تعذّر الاتصال بالإنترنت'), findsNothing);
    expect(find.byType(UpdateCard), findsNothing);
  });

  testWidgets('an answer that lands after the cap still raises the card', (tester) async {
    final late = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => late.future)));
    await tester.pump(const Duration(milliseconds: 2600));
    expect(find.text('HOME'), findsOneWidget, reason: 'opened at the cap');
    expect(find.byType(UpdateCard), findsNothing);
    late.complete(_newer());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(UpdateCard), findsOneWidget, reason: 'a real update still stops him');
  });

  testWidgets('a late answer with nothing new leaves him in the app', (tester) async {
    final late = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => late.future)));
    await tester.pump(const Duration(milliseconds: 2600));
    expect(find.text('HOME'), findsOneWidget);
    late.complete(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('HOME'), findsOneWidget);
    expect(find.byType(UpdateCard), findsNothing);
  });

  testWidgets('the home page is not built in any frame before the cap', (tester) async {
    final never = Completer<UpdateInfo?>();
    await tester.pumpWidget(_app(_FakeEngine(() => never.future)));
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('HOME'), findsNothing, reason: 'frame ${i + 1} at ${(i + 1) * 100}ms');
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('HOME'), findsOneWidget);
    never.complete(null);
    await tester.pump(const Duration(seconds: 13));
  });
}
