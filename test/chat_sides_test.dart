import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/chat_people.dart';
import 'package:quran_rooms/chat_thread_page.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _fonts() async {
  for (final f in [
    ['Cairo', 'assets/fonts/Amiri-Regular.ttf'],
    ['AmiriText', 'assets/fonts/Amiri-Regular.ttf'],
    ['AmiriQuran', 'assets/fonts/AmiriQuran.ttf'],
  ]) {
    final l = FontLoader(f[0]);
    l.addFont(rootBundle.load(f[1]));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  testWidgets('chat sides', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 800));
    final pal = kPalettes[kDefaultThemeIdx];
    const person = ChatPerson(
      id: 'demo',
      name: 'سلمى',
      country: 'مصر',
      cc: 'EG',
      bio: '',
      photo: false,
      updated: 0,
      age: 21,
    );
    final t = buildTheme(pal);
    await tester.pumpWidget(MaterialApp(
      theme: t.copyWith(textTheme: t.textTheme.apply(fontFamily: 'AmiriText')),
      builder: (c, w) => Directionality(
        textDirection: TextDirection.rtl,
        child: DefaultTextStyle(
          style: TextStyle(color: pal.text, fontSize: 14, height: 1.5),
          child: w!,
        ),
      ),
      home: const ChatThreadPage(
        person: person,
        preview: true,
        typing: false,
        messages: [
          ChatMessage(text: 'ما تيجي ارن عليكي كدا', mine: false, at: '٢:٠٢ م'),
          ChatMessage(text: 'هههه ماشي، قولّي امتى وأنا موجودة', mine: true, at: '٢:٠٤ م'),
          ChatMessage(text: 'فينك', mine: false, at: '٢:٠١ م'),
        ],
      ),
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await expectLater(find.byType(ChatThreadPage), matchesGoldenFile('goldens/chat_sides.png'));
  });
}
