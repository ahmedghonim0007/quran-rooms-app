import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/chat_page.dart';
import 'package:quran_rooms/chat_people.dart';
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

/// The page as the app shows it: on its own ground, inside the shell's
/// Material, with the bar at the bottom out of the shot.
Widget _page(Widget child, Pal pal) => Material(
  color: pal.bg,
  child: SafeArea(child: child),
);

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

  // The people of the chat: same gender only, as the server answers.
  testWidgets('the chat people page', (tester) async {
    final key = GlobalKey();
    const feed = ChatFeed(
      gender: 'male',
      people: <ChatPerson>[
        ChatPerson(
          id: 'khaledq7',
          name: 'خالد محمود',
          age: 24,
          online: true,
          country: 'السعودية',
          cc: 'SA',
          bio: 'طالب في كلية الشريعة، بحب التلاوة والقراءات',
          photo: false,
          updated: 5,
        ),
        ChatPerson(
          id: 'mustafam3',
          name: 'مصطفى عبد الرحمن',
          age: 31,
          lastSeen: 1797367000000,
          country: 'الأردن',
          cc: 'JO',
          bio: 'حافظ للقرآن، بسمّع في المسجد القريب مننا كل جمعة',
          photo: false,
          updated: 4,
        ),
        ChatPerson(
          id: 'youssef9x',
          name: 'يوسف',
          age: 19,
          hidden: true,
          country: 'مصر',
          cc: 'EG',
          bio: '',
          photo: false,
          updated: 3,
        ),
        ChatPerson(
          id: 'omarb22',
          name: 'عمر بن سالم',
          age: 27,
          lastSeen: 1797357000000,
          country: 'المغرب',
          cc: 'MA',
          bio: 'مهندس، بقرأ في التفسير كل يوم صفحة',
          photo: false,
          updated: 2,
        ),
      ],
    );
    await _open(
      tester,
      _page(const ChatPeoplePage(preview: feed), pal),
      pal,
      const Size(360, 800),
      key,
    );
    await _shot(tester, key, 'chat_people');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The bar itself: five items, الدردشات in the middle with the bigger icon.
  testWidgets('the bottom bar with the chat tab', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Material(
        color: pal.bg,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: app.AppNavBar(p: pal, tab: 2, onTap: (_) {}),
        ),
      ),
      pal,
      const Size(360, 140),
      key,
    );
    await _shot(tester, key, 'chat_navbar');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // Nobody else is registered: the page is empty, as he asked.
  testWidgets('the chat page when nobody else is registered', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      _page(const ChatPeoplePage(preview: ChatFeed(gender: 'male')), pal),
      pal,
      const Size(360, 800),
      key,
    );
    await _shot(tester, key, 'chat_empty');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
