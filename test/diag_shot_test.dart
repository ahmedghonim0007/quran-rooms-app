import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/adhan_plan.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/prayer_screen.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The prayer-times screen at 393 points wide in its three states: clean, with
/// the diagnostics held open from the title, and with the one-line warning the
/// phone raises only when notifications are actually off.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _wrap(GlobalKey key, Widget page) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[0]),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Scaffold(body: page),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

Future<void> _frames(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

const String _cairo =
    '{"place":{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"},"method":0,"hanafi":false}';

Map<String, Object?> _diag(String perm) => <String, Object?>{
      'sdk': 34,
      'perm': perm,
      'enabled': true,
      'chPre': 'on 4',
      'chAdhan': 'on 4',
      'chNext': 'on 3',
      'exact': true,
      'battery': false,
      'nextAt': 0,
      'planned': 96,
      'adhanArmed': 24,
      'reminders': 72,
      'last': '-',
      'strip': '01:45 sync ok 7302 adhan_reminder',
      'lastAt': 0,
      'asked': true,
      'vibrate': true,
    };

Future<void> _boot(WidgetTester tester, String perm) async {
  SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'prayer_v1': _cairo});
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1179, 2556); // 393 x 852 points at 3x
  tester.view.devicePixelRatio = 3;
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(AdhanAlarms.ch, (call) async {
    switch (call.method) {
      case 'status':
        return <String, Object?>{'notif': perm == 'granted', 'exact': true};
      case 'diag':
        return _diag(perm);
      case 'nextStrip':
        return true;
      default:
        return null;
    }
  });
}

void main() {
  test('the warning follows the phone, and only a real no', () {
    expect(notifOff(<String, Object?>{'perm': 'blocked'}), isTrue);
    expect(notifOff(<String, Object?>{'perm': 'denied'}), isTrue);
    expect(notifOff(<String, Object?>{'perm': 'granted'}), isFalse);
    // A reading that has not arrived is not a warning, and battery saving is
    // never one.
    expect(notifOff(const <String, Object?>{}), isFalse);
    expect(notifOff(<String, Object?>{'perm': 'granted', 'battery': false}), isFalse);
  });

  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  testWidgets('clean, then the diagnostics held open', (tester) async {
    await _boot(tester, 'granted');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_clean_393.png');

    await tester.longPress(find.text('مواقيت الصلاة'));
    await _frames(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await _frames(tester);
    await _shot(tester, key, '/downloads/diag_393.png');
  });

  testWidgets('the one line the phone raises when notifications are off', (tester) async {
    await _boot(tester, 'blocked');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const PrayerTimesPage()));
    await _frames(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await _frames(tester);
    await _shot(tester, key, '/downloads/prayer_warn_393.png');
    await tester.longPress(find.text('مواقيت الصلاة'));
    await _frames(tester);
    await tester.drag(find.byType(ListView).first, const Offset(0, -420));
    await _frames(tester);
    await _shot(tester, key, '/downloads/warn_diag_393.png');
  });
}
