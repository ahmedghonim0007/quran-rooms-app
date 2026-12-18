import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhan_plan.dart' show arClock;
import 'chat_net.dart';
import 'call_page.dart';
import 'call_cards.dart';
import 'calls_net.dart';
import 'chat_people.dart';
import 'i18n.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// One conversation with one person.
///
/// The look of it: his picture and name at the top, the messages as bubbles on
/// the two sides, and the typing field at the bottom.
///
/// [live] is the real conversation: the lines come from the server, a line he
/// writes goes back to it, and the screen asks for what is new while it is
/// open. Without it the page draws whatever [messages] it was handed, which is
/// what the shot tests use.
class ChatThreadPage extends StatefulWidget {
  const ChatThreadPage({
    super.key,
    required this.person,
    this.gender = 'male',
    this.messages = const <ChatMessage>[],
    this.typing = false,
    this.preview = false,
    this.previewFocused = false,
    this.live = false,
  });

  final ChatPerson person;

  /// The reader's own gender, which is also this person's.
  final String gender;

  final List<ChatMessage> messages;

  /// Whether the other side is typing right now.
  final bool typing;

  /// True in the shot tests: the field does not take focus and nothing sends.
  final bool preview;

  /// In the shot tests, shows the field as it looks with the keyboard up.
  final bool previewFocused;

  /// The real conversation: read from the server, written back to it, and kept
  /// up to date while the page is open.
  final bool live;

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
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _focused = false;

  /// The conversation as the server has it, oldest first.
  final List<ChatLine> _lines = <ChatLine>[];
  ChatPerson? _peer;
  Timer? _beat;
  bool _loading = false;
  bool _sending = false;
  String _err = '';
  String _sendErr = '';

  /// The newest line's stamp, so the next read asks only for what came after.
  int _lastAt = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!mounted) return;
      setState(() => _focused = _focus.hasFocus);
    });
    if (widget.live) {
      _loading = true;
      _poll();
      // A conversation that is open keeps up on its own: every few seconds it
      // asks for the lines that arrived after the last one it has.
      _beat = Timer.periodic(const Duration(seconds: 5), (_) => _poll());
    }
  }

  @override
  void dispose() {
    _beat?.cancel();
    _scroll.dispose();
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Reads what is new. A failed read leaves the lines already on the screen
  /// alone: losing the conversation because one request timed out would be
  /// worse than a dot that is a few seconds behind.
  Future<void> _poll() async {
    if (!widget.live || _sending) return;
    final feed = await fetchChatThread(widget.person.id, since: _lastAt);
    if (!mounted) return;
    if (!feed.ok) {
      setState(() {
        _loading = false;
        if (_lines.isEmpty) _err = feed.error;
      });
      return;
    }
    setState(() {
      _loading = false;
      _err = '';
      if (feed.peer != null) _peer = feed.peer;
      for (final line in feed.lines) {
        if (_lines.any((l) => l.id == line.id)) continue;
        _lines.add(line);
        if (line.at > _lastAt) _lastAt = line.at;
      }
      _lines.sort((a, b) => a.at.compareTo(b.at));
    });
    _follow();
  }

  /// Keeps the newest line in view. He can scroll up to read older lines
  /// without the page pulling him back down.
  void _follow() {
    if (!_scroll.hasClients) return;
    final at = _scroll.position;
    if (at.maxScrollExtent - at.pixels > 140) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  /// Writes what is in the field. The line only leaves the field once the
  /// server has it, so a message that failed is still there to try again.
  Future<void> _send() async {
    if (!widget.live || _sending) return;
    final text = _field.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _sending = true;
      _sendErr = '';
    });
    final why = await sendChatLine(widget.person.id, text);
    if (!mounted) return;
    if (why.isEmpty) {
      _field.clear();
      setState(() => _sending = false);
      await _poll();
      return;
    }
    setState(() {
      _sending = false;
      _sendErr = switch (why) {
        'no_token' => t('مش قادرين نتأكد من حساب جوجل، سجّل دخول تاني'),
        'too_long' => t('الرسالة طويلة أوي'),
        'slow' => t('استنى شوية قبل ما تبعت تاني'),
        'gone' => t('الحساب ده مش موجود'),
        _ => t('الرسالة مابعتتش، جرب تاني'),
      };
    });
  }

  /// The lines the page draws, whichever way they arrived.
  List<ChatMessage> get _talk {
    if (!widget.live) return widget.messages;
    return <ChatMessage>[
      for (final l in _lines)
        ChatMessage(
          text: l.text,
          mine: l.mine,
          at: arClock(DateTime.fromMillisecondsSinceEpoch(l.at)),
        ),
    ];
  }

  /// Opens a call with this person. The room is made here, he is added to it,
  /// and this phone takes its own token and goes in.
  /// يسأل عن كود الكارت، ويتأكد منه على السيرفر، ويضيف دقايقه لرصيده.
  Future<bool> _askForCardCode(dynamic p) async {
    final ctl = TextEditingController();
    var busy = false;
    var error = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          backgroundColor: p.surface,
          title: Text(t('كود الكارت'),
              style: TextStyle(color: p.text, fontSize: 15)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                style: TextStyle(color: p.text),
                decoration: InputDecoration(
                  hintText: 'XXXX-XXXX',
                  hintStyle: TextStyle(color: p.icon.withValues(alpha: .5)),
                  errorText: error.isEmpty ? null : error,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                t('الكود بيتستخدم مرة واحدة، ودقايقه بتنزل على رصيدك'),
                style: TextStyle(color: p.icon, fontSize: 11.5),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.pop(ctx, false),
              child: Text(t('إلغاء'), style: TextStyle(color: p.icon)),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      final code = ctl.text.trim();
                      if (code.length < 6) {
                        setSt(() => error = t('الكود ناقص'));
                        return;
                      }
                      setSt(() {
                        busy = true;
                        error = '';
                      });
                      final r = await redeemCardCode(code);
                      if (r == null) {
                        setSt(() {
                          busy = false;
                          error = t('مش قادرين نتأكد من الكود دلوقتي');
                        });
                        return;
                      }
                      if (r['error'] != null) {
                        setSt(() {
                          busy = false;
                          error = r['error'] == 'used'
                              ? t('الكود ده اتستخدم قبل كده')
                              : t('الكود مش موجود');
                        });
                        return;
                      }
                      final prefs = await SharedPreferences.getInstance();
                      addRedeemedCard((r['minutes'] as int?) ?? 0,
                          '${r['code'] ?? code}', prefs: prefs);
                      if (ctx.mounted) Navigator.pop(ctx, true);
                    },
              child: Text(t('تأكيد'), style: TextStyle(color: p.accent)),
            ),
          ],
        ),
      ),
    );
    return ok == true;
  }

  Future<void> _startCall(ChatPerson person) async {
    final p = context.p;
    final card = callCards.value.isEmpty ? null : callCards.value.first;
    if (card == null && !kFreeCallUntilCards) {
      // مفيش كارت: المكالمة مش بتبدأ غير بكود كارت. الكود بيتأكد من السيرفر،
      // ودقايقه بتنزل على الكارت اللي في إيده.
      final got = await _askForCardCode(p);
      if (!got || !mounted) return;
    }
    final kind = await showModalBottomSheet<CallKind>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.call_rounded, color: p.icon),
              title: Text(t('مكالمة صوتية'), style: TextStyle(color: p.text, fontSize: 13.5)),
              onTap: () => Navigator.pop(ctx, CallKind.voice),
            ),
            ListTile(
              leading: Icon(Icons.videocam_rounded, color: p.icon),
              title: Text(t('مكالمة فيديو'), style: TextStyle(color: p.text, fontSize: 13.5)),
              onTap: () => Navigator.pop(ctx, CallKind.video),
            ),
          ],
        ),
      ),
    );
    if (kind == null) return;
    CallRoom? room = await callCreate(kind);
    if (room == null && callLastError == 'no_minutes') {
      // No card, no call: the server keeps the minutes, so this is where he
      // buys his way in rather than reading a "try later" line.
      if (!mounted) return;
      final got = await _askForCardCode(p);
      if (!got) return;
      room = await callCreate(kind);
    }
    if (room == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: p.surface,
          content: Text(t('مش قادرين نبدأ المكالمة دلوقتي'),
              style: TextStyle(color: p.text, fontSize: 12.5)),
        ),
      );
      return;
    }
    final made = room;
    await callAdd(made.id, person.id);
    final entry = await callToken(made.id);
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CallPage(
        roomId: made.id,
        kind: kind,
        title: person.name,
        isOwner: true,
        cardCode: callCards.value.isEmpty ? null : callCards.value.first.code,
        entry: entry,
      ),
    ));
  }

  Widget build(BuildContext context) {
    final p = context.p;
    // The presence in the header is the server's latest word about him, not
    // the one the list handed over when the page opened.
    final person = widget.live ? (_peer ?? widget.person) : widget.person;
    return Scaffold(
      backgroundColor: p.bg,
      body: DecoratedBox(
        // A soft wash from the top of the page down to the app's own ground, so
        // the bubbles sit on something instead of on flat black.
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color.lerp(p.bg, p.accent, .055)!,
              Color.lerp(p.bg, p.accent, .015)!,
              p.bg,
            ],
            stops: const <double>[0, .42, 1],
          ),
        ),
        child: Column(
          children: [
            _header(p, person),
            Expanded(
              // A conversation reads from the top: «اليوم» first, then the
              // lines under it in the order they were said. A short thread sits
              // at the top of the page instead of floating over an empty one,
              // and the view follows the newest line down when it grows.
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                children: [
                  _dayLine(p),
                  ..._thread(p),
                  if (widget.typing) _typing(p),
                  if (widget.live && _loading && _lines.isEmpty) _waiting(p),
                  if (widget.live && !_loading && _err.isNotEmpty)
                    _note(
                      p,
                      _err == 'no_token'
                          ? t('مش قادرين نتأكد من حساب جوجل، سجّل دخول تاني')
                          : _err == 'gone'
                          ? t('الحساب ده مش موجود')
                          : t('مش قادرين نجيب الرسائل دلوقتي، جرب تاني'),
                    ),
                  if (widget.live &&
                      !_loading &&
                      _err.isEmpty &&
                      _lines.isEmpty)
                    _note(p, t('مفيش رسائل لسه — اكتب أول رسالة')),
                ],
              ),
            ),
            _composer(p),
          ],
        ),
      ),
    );
  }

  /// The messages in the order they were said, oldest first, with his picture
  /// at the start of each run of his own lines.
  List<Widget> _thread(Pal p) {
    final ms = _talk;
    final out = <Widget>[];
    for (var i = 0; i < ms.length; i++) {
      final m = ms[i];
      final newer = i + 1 < ms.length ? ms[i + 1] : null;
      final older = i > 0 ? ms[i - 1] : null;
      // The picture belongs to the oldest line of a run.
      final startsRun = older == null || older.mine != m.mine;
      final endsRun = newer == null || newer.mine != m.mine;
      out.add(_bubble(p, m, startsRun: startsRun, endsRun: endsRun));
    }
    return out;
  }

  Widget _header(Pal p, ChatPerson person) {
    final presence = presenceLine(person);
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 14, 10),
      decoration: BoxDecoration(
        color: p.bg.withValues(alpha: .55),
        border: Border(bottom: BorderSide(color: p.line(.08))),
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
                // السطر الأول: الاسم، وبعده السن والنوع والبلد بعلمه.
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        person.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      [
                        if (person.age > 0)
                          tp('{n} سنة', {'n': arDigits(person.age)}),
                        t(widget.gender == 'female' ? 'أنثى' : 'ذكر'),
                      ].join(' · '),
                      style: TextStyle(fontSize: 11, color: socialMuted(p)),
                    ),
                    if (person.country.isNotEmpty) ...[
                      Text(
                        ' · ',
                        style: TextStyle(fontSize: 11, color: socialMuted(p)),
                      ),
                      if (person.cc.isNotEmpty)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 3),
                          child: Text(
                            flagEmoji(person.cc),
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      Flexible(
                        child: Text(
                          person.country,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11, color: socialMuted(p)),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                // السطر التاني: آخر ظهور.
                if (presence.isNotEmpty)
                  Row(
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: person.online
                              ? const Color(0xFF34D399)
                              : Colors.transparent,
                          border: person.online
                              ? null
                              : Border.all(
                                  color: socialMuted(p).withValues(alpha: .55),
                                  width: 1,
                                ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          presence,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: person.online
                                ? const Color(0xFF34D399)
                                : socialMuted(p),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The first read of a conversation, while the lines are still on their way.
  Widget _waiting(Pal p) => Center(
    child: Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 14),
      child: SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: p.accent.withValues(alpha: .7),
        ),
      ),
    ),
  );

  /// One quiet line in the middle of the page: nothing to show yet, or a read
  /// that did not come back.
  Widget _note(Pal p, String line) => Center(
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: Text(
        line,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, height: 1.5, color: socialMuted(p)),
      ),
    ),
  );

  /// The date, as a thin pill drawn with a hairline instead of a grey blob.
  Widget _dayLine(Pal p) => Center(
    child: Container(
      margin: const EdgeInsets.only(top: 2, bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.accent.withValues(alpha: .22)),
      ),
      child: Text(
        t('اليوم'),
        style: TextStyle(fontSize: 10.5, color: socialMuted(p), letterSpacing: .3),
      ),
    ),
  );

  /// One message. Mine sits on the left in the app's gold, a soft gradient
  /// rather than a flat fill; his sits on the right on the app's surface with a
  /// raised edge and his picture beside the start of each run.
  Widget _bubble(
    Pal p,
    ChatMessage m, {
    required bool startsRun,
    required bool endsRun,
  }) {
    const big = Radius.circular(22);
    final gapBottom = endsRun ? 16.0 : 4.0;
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 262),
      margin: EdgeInsets.only(top: startsRun ? 0 : 4, bottom: gapBottom),
      padding: const EdgeInsets.fromLTRB(15, 11, 15, 8),
      decoration: BoxDecoration(
        color: m.mine ? null : p.surface,
        gradient: m.mine
            ? LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: <Color>[p.accent, Color.lerp(p.accent, p.bg, .16)!],
              )
            : null,
        borderRadius: BorderRadiusDirectional.only(
          topStart: big,
          topEnd: big,
          // The tail sits on the outer edge: the left for my own line, the
          // right for his, and only on the last line of a run.
          bottomStart: Radius.circular(m.mine ? 22 : (endsRun ? 7 : 22)),
          bottomEnd: Radius.circular(m.mine ? (endsRun ? 7 : 22) : 22),
        ),
        border: m.mine
            ? Border.all(color: p.accent.withValues(alpha: .35))
            : Border.all(color: p.line(.14)),
        boxShadow: m.mine
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .28),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            m.text,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.65,
              color: m.mine ? p.onAccent : p.text,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            m.at,
            style: TextStyle(
              fontSize: 9,
              letterSpacing: .2,
              color: (m.mine ? p.onAccent : socialMuted(p)).withValues(alpha: .55),
            ),
          ),
        ],
      ),
    );

    if (m.mine) {
      return Align(alignment: Alignment.centerRight, child: bubble);
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          bubble,
          const SizedBox(width: 7),
          // Only the oldest line of a run carries the picture, so a run of
          // three reads as one person talking. It sits on the bubble's own
          // bottom line, not the space under it, at the far edge of his side.
          Padding(
            padding: EdgeInsets.only(bottom: gapBottom),
            child: SizedBox(
              width: 28,
              height: 28,
              child: startsRun
                  ? _ThreadFace(person: widget.person, p: p, size: 28)
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _typing(Pal p) => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.line(.14)),
      ),
      child: Text(t('بيكتب…'), style: TextStyle(fontSize: 11.5, color: socialMuted(p))),
    ),
  );

  Widget _composer(Pal p) {
    final on = _focused || widget.previewFocused;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: p.bg.withValues(alpha: .72),
        border: Border(top: BorderSide(color: p.line(.08))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: on
                            ? p.accent.withValues(alpha: .85)
                            : p.line(.10),
                        width: on ? 1.2 : 1,
                      ),
                      boxShadow: on
                          ? [
                              BoxShadow(
                                color: p.accent.withValues(alpha: .16),
                                blurRadius: 12,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: TextField(
                      controller: _field,
                      focusNode: _focus,
                      readOnly: widget.preview,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      style: TextStyle(fontSize: 13.5, color: p.text),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: t('اكتب رسالة…'),
                        hintStyle: TextStyle(fontSize: 13, color: socialMuted(p)),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 13,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                // The call sits with the writing, the way it does in every
                // messenger he uses: the header keeps the name, the picture
                // and the presence, and the call is one thumb away.
                GestureDetector(
                  onTap: () => _startCall(widget.person),
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: socialCard(p).last,
                      border: Border.all(color: socialEdge(p, .22)),
                    ),
                    child: Icon(
                      Icons.call_rounded,
                      size: 20,
                      color: p.icon,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                // The tap that sends, and the only one: the field keeps what he
                // wrote until the server has it.
                GestureDetector(
                  onTap: _send,
                  behavior: HitTestBehavior.opaque,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: <Color>[
                          p.accent,
                          Color.lerp(p.accent, p.bg, .18)!,
                        ],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: p.accent.withValues(alpha: .22),
                          blurRadius: 12,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: _sending
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: p.onAccent,
                            ),
                          )
                        : Icon(
                            Icons.near_me_rounded,
                            size: 20,
                            color: p.onAccent,
                          ),
                  ),
                ),
              ],
            ),
            if (widget.live && _sendErr.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 7, left: 4, right: 4),
                child: Text(
                  _sendErr,
                  style: TextStyle(fontSize: 11, color: socialMuted(p)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ThreadFace extends StatelessWidget {
  const _ThreadFace({required this.person, required this.p, this.size = 38});

  final ChatPerson person;
  final Pal p;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = person.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0])
        .join();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.accent.withValues(alpha: .16),
        border: Border.all(color: p.accent.withValues(alpha: .35)),
      ),
      child: Text(
        initials.isEmpty ? '؟' : initials,
        style: TextStyle(
          fontSize: size * .34,
          fontWeight: FontWeight.w800,
          color: p.accent,
        ),
      ),
    );
    if (!person.photo) return fallback;
    return ClipOval(
      child: Image.network(
        person.photoUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}
