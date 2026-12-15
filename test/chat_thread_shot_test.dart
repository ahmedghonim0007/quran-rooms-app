import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/chat_people.dart';
import 'package:quran_rooms/chat_thread_page.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    await (FontLoader(e.key)..addFont(
          Future.value(ByteData.sublistView(File(e.value).readAsBytesSync())),
        ))
        .load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync())
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync()))))
        .load();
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

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await rb.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _open(
  WidgetTester tester,
  Widget home,
  Pal pal,
  Size size,
  GlobalKey key,
) async {
  tester.view.physicalSize = Size(size.width * 3, size.height * 3);
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(home, pal)));
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد غنيم',
      'gender': 'ذكر',
      'country': 'مصر',
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
  });

  const khaled = ChatPerson(
    id: 'khaledq7',
    name: 'خالد محمود',
    country: 'السعودية',
    cc: 'SA',
    bio: 'طالب في كلية الشريعة',
    photo: false,
    updated: 5,
    age: 24,
  );

  testWidgets('the conversation inside', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Material(
        color: pal.bg,
        child: const ChatThreadPage(
          person: khaled,
          preview: true,
          messages: <ChatMessage>[
            ChatMessage(
              text: 'السلام عليكم، إزيك يا أحمد',
              mine: false,
              at: '٩:١٢ م',
            ),
            ChatMessage(
              text: 'وعليكم السلام، الحمد لله',
              mine: true,
              at: '٩:١٣ م',
            ),
            ChatMessage(
              text:
                  'كنت بسمع تلاوة الصبح وحبيت أسألك عن القرّاء اللي في التطبيق',
              mine: false,
              at: '٩:١٣ م',
            ),
            ChatMessage(
              text: 'في المشاري والحصري والمنشاوي، وكل واحد مقسّم بالسور',
              mine: true,
              at: '٩:١٤ م',
            ),
            ChatMessage(
              text: 'جزاك الله خير، هجربهم دلوقتي',
              mine: false,
              at: '٩:١٤ م',
            ),
          ],
        ),
      ),
      pal,
      const Size(360, 760),
      key,
    );
    await _shot(tester, key, 'chat_thread');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the conversation with him typing', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Material(
        color: pal.bg,
        child: const ChatThreadPage(
          person: khaled,
          preview: true,
          typing: true,
          messages: <ChatMessage>[
            ChatMessage(
              text: 'السلام عليكم، إزيك يا أحمد',
              mine: false,
              at: '٩:١٢ م',
            ),
            ChatMessage(
              text: 'وعليكم السلام، الحمد لله',
              mine: true,
              at: '٩:١٣ م',
            ),
          ],
        ),
      ),
      pal,
      const Size(360, 560),
      key,
    );
    await _shot(tester, key, 'chat_thread_typing');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
