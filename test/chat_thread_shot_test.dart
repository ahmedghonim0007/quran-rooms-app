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
    online: true,
  );

  const talk = <ChatMessage>[
    ChatMessage(text: 'السلام عليكم، إزيك يا أحمد', mine: false, at: '٩:١٢ م'),
    ChatMessage(text: 'وعليكم السلام، الحمد لله', mine: true, at: '٩:١٣ م'),
    ChatMessage(
      text: 'كنت بسمع تلاوة الصبح وحبيت أسألك عن القرّاء اللي في التطبيق',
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
  ];

  testWidgets('the conversation inside', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      const ChatThreadPage(person: khaled, preview: true, messages: talk),
      pal,
      const Size(360, 760),
      key,
    );
    await _shot(tester, key, 'chat_thread');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The field focused, with the room the keyboard takes.
  testWidgets('the conversation with the field focused', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Stack(
        children: [
          Positioned.fill(
            child: MediaQuery(
              data: const MediaQueryData(
                viewInsets: EdgeInsets.only(bottom: 286),
              ),
              child: const ChatThreadPage(
                person: khaled,
                preview: true,
                previewFocused: true,
                messages: talk,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 286,
            child: _Keyboard(p: pal),
          ),
        ],
      ),
      pal,
      const Size(360, 760),
      key,
    );
    await _shot(tester, key, 'chat_thread_focus');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// The space the phone's keyboard takes, drawn so the render shows the screen
/// as it is with the keyboard open. The keys themselves belong to the phone.
class _Keyboard extends StatelessWidget {
  const _Keyboard({required this.p});
  final Pal p;

  @override
  Widget build(BuildContext context) {
    Widget row(List<double> widths) => Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final w in widths)
            Container(
              width: w,
              height: 34,
              margin: const EdgeInsets.symmetric(horizontal: 2.5),
              decoration: BoxDecoration(
                color: Color.lerp(p.bg, p.text, .10),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 12, 6, 6),
      decoration: BoxDecoration(
        color: Color.lerp(p.bg, p.text, .03),
        border: Border(top: BorderSide(color: p.line(.12))),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .35),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          row(<double>[28, 28, 28, 28, 28, 28, 28, 28, 28, 28]),
          row(<double>[28, 28, 28, 28, 28, 28, 28, 28, 28]),
          row(<double>[42, 28, 28, 28, 28, 28, 28, 42]),
          row(<double>[60, 150, 60]),
        ],
      ),
    );
  }
}
