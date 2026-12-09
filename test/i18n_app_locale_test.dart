import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/i18n_full.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

/// Pumps the real app root in every language the picker offers. A locale the
/// Material delegates do not know, or a direction that does not match the
/// language, throws here instead of on his phone.
void main() {
  setUpAll(() async {
    // Without the real fonts the fallback face measures wider and a row can
    // overflow in the test that would never overflow on the phone.
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    final ui = File('/tmp/mixed.ttf');
    if (ui.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(ui.readAsBytesSync())));
      await l.load();
    }
  });

  testWidgets('the app root builds in every offered language', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    app.prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;

    final codes = <String>['ar', 'en', 'en_US', ...kFull.keys];
    final problems = <String>[];
    for (final code in codes) {
      gLang = code;
      langTick.value++;
      await tester.pumpWidget(const app.App());
      await tester.pump(const Duration(milliseconds: 16));
      final error = tester.takeException();
      if (error != null) problems.add('$code: $error');
      final dir = Directionality.of(tester.element(find.byType(Scaffold).first));
      final want = kRtl.contains(code) ? TextDirection.rtl : TextDirection.ltr;
      if (dir != want) problems.add('$code: reads $dir, wanted $want');
    }
    gLang = 'ar';
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
