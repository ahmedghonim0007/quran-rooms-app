import 'package:flutter/material.dart';

import 'chat_people.dart';
import 'i18n.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// One conversation with one person.
///
/// The look of it: his picture and name at the top, the messages as bubbles on
/// the two sides, and the typing field at the bottom. The messages themselves
/// are passed in; where they come from is the next piece of work.
class ChatThreadPage extends StatefulWidget {
  const ChatThreadPage({
    super.key,
    required this.person,
    this.gender = 'male',
    this.messages = const <ChatMessage>[],
    this.typing = false,
    this.preview = false,
  });

  final ChatPerson person;

  /// The reader's own gender, which is also this person's.
  final String gender;

  final List<ChatMessage> messages;

  /// Whether the other side is typing right now.
  final bool typing;

  /// True in the shot tests: the field does not take focus and nothing sends.
  final bool preview;

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

/// One line in the conversation. [mine] decides which side it sits on and which
/// colour it wears.
class ChatMessage {
  const ChatMessage({required this.text, required this.mine, required this.at});

  final String text;
  final bool mine;
  final String at;
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final person = widget.person;
    return Scaffold(
      backgroundColor: p.bg,
      body: Column(
        children: [
          _header(p, person),
          Expanded(
            // Anchored to the bottom the way a conversation is: the newest line
            // sits just above the field, and a short thread does not float at the
            // top of an empty page.
            child: ListView(
              reverse: true,
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
              children: [
                if (widget.typing) _typing(p),
                for (final m in widget.messages.reversed) _bubble(p, m),
                _dayLine(p),
              ],
            ),
          ),
          _composer(p),
        ],
      ),
    );
  }

  Widget _header(Pal p, ChatPerson person) => Container(
    padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: p.line(.10))),
    ),
    child: Row(
      children: [
        IconButton(
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_forward_rounded, size: 20, color: p.icon),
        ),
        _ThreadFace(person: person, p: p),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                person.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if (person.age > 0)
                    tp('{n} سنة', {'n': arDigits(person.age)}),
                  t(widget.gender == 'female' ? 'أنثى' : 'ذكر'),
                ].join(' · '),
                style: TextStyle(fontSize: 11, color: p.dim),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _dayLine(Pal p) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 2, bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line(.08)),
      ),
      child: Text(t('اليوم'), style: TextStyle(fontSize: 10.5, color: p.dim)),
    ),
  );

  /// One message. Mine sits on the right in the app's gold, theirs on the left
  /// on the app's own surface, and the corner nearest its sender is tighter so
  /// the bubble points at the person who said it.
  Widget _bubble(Pal p, ChatMessage m) => Align(
    alignment: m.mine
        ? AlignmentDirectional.centerEnd
        : AlignmentDirectional.centerStart,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 268),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(13, 9, 13, 7),
      decoration: BoxDecoration(
        color: m.mine ? p.accent : p.surface,
        borderRadius: BorderRadiusDirectional.only(
          topStart: const Radius.circular(17),
          topEnd: const Radius.circular(17),
          bottomStart: Radius.circular(m.mine ? 17 : 5),
          bottomEnd: Radius.circular(m.mine ? 5 : 17),
        ),
        border: m.mine ? null : Border.all(color: p.line(.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            m.text,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.6,
              color: m.mine ? p.onAccent : p.text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            m.at,
            style: TextStyle(
              fontSize: 9.5,
              color: (m.mine ? p.onAccent : p.dim).withValues(alpha: .75),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _typing(Pal p) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.line(.10)),
      ),
      child: Text(t('بيكتب…'), style: TextStyle(fontSize: 11.5, color: p.dim)),
    ),
  );

  Widget _composer(Pal p) => Container(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    decoration: BoxDecoration(
      border: Border(top: BorderSide(color: p.line(.10))),
    ),
    child: SafeArea(
      top: false,
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: p.line(.10)),
              ),
              child: TextField(
                controller: _field,
                readOnly: widget.preview,
                style: TextStyle(fontSize: 13.5, color: p.text),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: t('اكتب رسالة…'),
                  hintStyle: TextStyle(fontSize: 13, color: p.dim),
                  contentPadding: const EdgeInsets.symmetric(vertical: 13),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
            child: Icon(Icons.send_rounded, size: 21, color: p.onAccent),
          ),
        ],
      ),
    ),
  );
}

class _ThreadFace extends StatelessWidget {
  const _ThreadFace({required this.person, required this.p});

  final ChatPerson person;
  final Pal p;

  @override
  Widget build(BuildContext context) {
    final initials = person.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0])
        .join();
    final fallback = Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.accent.withValues(alpha: .16),
        border: Border.all(color: p.accent.withValues(alpha: .35)),
      ),
      child: Text(
        initials.isEmpty ? '؟' : initials,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          color: p.accent,
        ),
      ),
    );
    if (!person.photo) return fallback;
    return ClipOval(
      child: Image.network(
        person.photoUrl,
        width: 38,
        height: 38,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}
