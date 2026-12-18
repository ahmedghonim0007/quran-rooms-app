// A throwaway entry point: draws the conversation screen on its own, with
// sample lines, so the layout can be looked at without an account.
import 'package:flutter/material.dart';

import 'chat_people.dart';
import 'chat_thread_page.dart';
import 'theme.dart';

void main() {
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
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildTheme(pal),
    builder: (c, w) => Directionality(
      textDirection: TextDirection.rtl,
      child: DefaultTextStyle(
        style: TextStyle(color: pal.text, fontSize: 14, height: 1.5),
        child: w!,
      ),
    ),
    home: ChatThreadPage(
      person: person,
      preview: true,
      typing: true,
      messages: const [
        ChatMessage(text: 'السلام عليكم', mine: false, at: '٩:٤١ م'),
        ChatMessage(text: 'وعليكم السلام ورحمة الله', mine: true, at: '٩:٤٢ م'),
        ChatMessage(text: 'عامل ايه؟', mine: false, at: '٩:٤٢ م'),
        ChatMessage(text: 'الحمد لله بخير، ربنا يخليك', mine: true, at: '٩:٤٣ م'),
        ChatMessage(text: 'زى الفل، ما تيجى ارن عليكى كدا', mine: false, at: '٩:٤٤ م'),
        ChatMessage(text: 'هههه ماشي، قولّي امتى وأنا موجودة', mine: true, at: '٩:٤٥ م'),
      ],
    ),
  ));
}
