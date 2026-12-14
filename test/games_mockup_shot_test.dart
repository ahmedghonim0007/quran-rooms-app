import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/theme.dart';

Future<void> _fonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
    'Roboto': 'assets/fonts/Cairo-var.ttf',
    'AmiriText': 'assets/fonts/Amiri-Regular.ttf',
    'AmiriQuran': 'assets/fonts/AmiriQuran.ttf'
  }.entries) {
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
}

class _Game {
  const _Game(this.name, this.sub, this.icon, this.coins, this.color);
  final String name, sub;
  final IconData icon;
  final int coins;
  final Color color;
}

String _ar(String s) => s.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

const _games = <_Game>[
  _Game('خمّن الآية', 'اسمع الآية واختار السورة', Icons.headphones_rounded, 25, Color(0xFF7E5BD6)),
  _Game('كمّل الحديث', 'أكمل آخر الحديث من أربع اختيارات', Icons.menu_book_rounded, 30, Color(0xFF1F7A5A)),
  _Game('رتّب الكلمات', 'رتّب كلمات الذكر بالترتيب الصح', Icons.swap_vert_rounded, 20, Color(0xFFB4762A)),
  _Game('أسئلة الأنبياء', 'سؤال وجواب في قصص الأنبياء', Icons.auto_awesome_rounded, 35, Color(0xFF2A6FA8)),
  _Game('عداد التسبيح', 'سبّح واجمع نقاط كل يوم', Icons.fingerprint_rounded, 15, Color(0xFFA8496B)),
  _Game('تحدي الأذكار', 'قول الذكر الصح في وقته', Icons.wb_twilight_rounded, 25, Color(0xFF4A6B2A)),
];

class GamesScreen extends StatelessWidget {
  const GamesScreen({super.key, this.coins = 1240});
  final int coins;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    const gold = Color(0xFFE3B65E);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: p.icon),
        title: Text('الألعاب',
            style: TextStyle(fontFamily: 'Cairo', fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 14),
            child: Center(
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
                decoration: BoxDecoration(
                  color: p.raised,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: gold.withValues(alpha: .55)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.monetization_on_rounded, size: 16, color: gold),
                  const SizedBox(width: 5),
                  Text(_ar('$coins'),
                      style: TextStyle(
                          fontFamily: 'Cairo', fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
                ]),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: gold.withValues(alpha: .35)),
            ),
            child: Row(children: [
              const Icon(Icons.monetization_on_rounded, size: 30, color: gold),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('رصيدك',
                      style: TextStyle(
                          fontFamily: 'Cairo', fontSize: 11.5, color: p.dim, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text('١٢٤٠ عملة',
                      style: TextStyle(
                          fontFamily: 'Cairo', fontSize: 19, fontWeight: FontWeight.w900, color: p.text)),
                ]),
              ),
              Text('+٤٠ النهارده',
                  style: TextStyle(
                      fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w800, color: p.accent)),
            ]),
          ),
          const SizedBox(height: 16),
          Text('العب واكسب',
              style: TextStyle(
                  fontFamily: 'Cairo', fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 10),
          for (final g in _games) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: p.text.withValues(alpha: .10)),
              ),
              child: Row(children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: g.color.withValues(alpha: .22),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(g.icon, size: 23, color: g.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(g.name,
                        style: TextStyle(
                            fontFamily: 'Cairo', fontSize: 13.5, fontWeight: FontWeight.w800, color: p.text)),
                    const SizedBox(height: 3),
                    Text(g.sub,
                        style: TextStyle(fontFamily: 'Cairo', fontSize: 11, height: 1.6, color: p.dim)),
                  ]),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.fromLTRB(9, 5, 9, 5),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.monetization_on_rounded, size: 13, color: gold),
                    const SizedBox(width: 4),
                    Text('+${_ar('${g.coins}')}',
                        style: TextStyle(
                            fontFamily: 'Cairo',
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                            color: p.text)),
                  ]),
                ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

void main() {
  testWidgets('games list', (tester) async {
    await _fonts();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: const GamesScreen(),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/games_list.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
