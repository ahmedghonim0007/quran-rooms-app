import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/update_card.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _frames(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

Pal _pal(String key) => kPalettes.firstWhere((p) => p.key == key);

Widget _page(GlobalKey key, Pal p, Widget card, {String? caption = 'يلزم تحديث التطبيق قبل المتابعة'}) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: UpdateGate(card: card, caption: caption),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

const _notes = <String>[
  'الحلقات بقت بتفتح جوه التطبيق من غير مشاكل',
  'صورة كل حلقة من يوتيوب ظاهرة في القايمة',
  'النسخة بقت أصغر 14 ميجا',
];

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  });

  setUp(() {
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 20, 30));
  });

  for (final k in ['violet', 'sand']) {
    testWidgets('update card states: $k', (tester) async {
      tester.view.physicalSize = const Size(1179, 2550);
      tester.view.devicePixelRatio = 3;
      const total = 1500000;
      final states = <String, Widget>{
        'offline': const UpdateCard(
            version: '', totalBytes: 0, notes: <String>[], stage: UpdateStage.failed, offline: true),
        'offline_open': const UpdateCard(
            version: '',
            totalBytes: 0,
            notes: <String>[],
            stage: UpdateStage.failed,
            offline: true,
            notice: 'سيتم فتح التطبيق بدون التحديث.'),
        'available': const UpdateCard(version: '1.0.218', totalBytes: total, notes: _notes),
        'downloading': const UpdateCard(
            version: '1.0.218', totalBytes: total, notes: _notes,
            stage: UpdateStage.downloading, receivedBytes: 690000),
        'failed': const UpdateCard(
            version: '1.0.218', totalBytes: total, notes: _notes, stage: UpdateStage.failed),
      };
      for (final e in states.entries) {
        final key = GlobalKey();
        await tester.pumpWidget(_page(key, _pal(k), e.value,
            caption: e.key.startsWith('offline') ? null : 'يلزم تحديث التطبيق قبل المتابعة'));
        await _frames(tester);
        await _shot(tester, key, '/downloads/update_${e.key}_$k.png');
      }
    });
  }
}
