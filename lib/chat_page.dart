import 'dart:async';

import 'package:flutter/material.dart';

import 'call_page.dart';
import 'call_cards.dart';
import 'calls_net.dart';
import 'chat_people.dart';
import 'friends_net.dart';
import 'chat_thread_page.dart';
import 'i18n.dart';
import 'main.dart' show countryLabel, publishPublicCopy, userGender;
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// الدردشات: the people registered in the chat.
///
/// One page, one list. Who appears in it is decided by the worker: it verifies
/// the Google token this phone signs in with, reads the gender bound to that
/// account, and answers with people of that gender only. There is no switch
/// here that could show anyone else, because the phone is never asked.
class ChatPeoplePage extends StatefulWidget {
  const ChatPeoplePage({super.key, this.preview, this.chrome = true});

  /// Renders this list instead of asking the server. Used by the shot tests so
  /// the design can be looked at without a Google session.
  final ChatFeed? preview;

  /// Whether the page draws its own title. Inside [SocialTab] the switch above
  /// already names the two halves, so the title would be the second one.
  final bool chrome;

  @override
  State<ChatPeoplePage> createState() => _ChatPeoplePageState();
}

class _ChatPeoplePageState extends State<ChatPeoplePage> {
  ChatFeed? _feed;
  bool _busy = false;

  /// The calls waiting for him: rooms a friend opened and put him in. Asked for
  /// every twenty seconds while this page is open, so a call is never missed
  /// because nobody sent a link.
  List<WaitingCall> _waiting = const <WaitingCall>[];
  Timer? _waitTimer;

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _feed = widget.preview;
    } else {
      _load();
      _pollCalls();
      _waitTimer = Timer.periodic(const Duration(seconds: 20), (_) => _pollCalls());
    }
  }

  Future<void> _pollCalls() async {
    if (widget.preview != null) return;
    final list = await callsMine();
    if (!mounted) return;
    setState(() => _waiting = list);
  }

  /// The card a call puts at the top of the chats. An invitation asks with
  /// موافق and لا; a room he is already in offers to join; and the owner is
  /// told when someone he invited said no.
  Widget _callCard(Pal p, WaitingCall c) {
    final declined = c.mine && c.declined.isNotEmpty;
    final invite = c.invited;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: p.raised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: invite ? p.accent : p.line(.12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(c.kind == CallKind.video ? Icons.videocam_rounded : Icons.call_rounded,
                    size: 18, color: p.icon),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    declined
                        ? t('تم رفض المكالمة')
                        : invite
                        ? (c.ownerName.isEmpty
                            ? t('مكالمة جاية')
                            : tp('{n} بيكلمك', {'n': c.ownerName}))
                        : (c.ownerName.isEmpty
                            ? t('مكالمة شغالة')
                            : tp('مكالمة مع {n}', {'n': c.ownerName})),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: p.text),
                  ),
                ),
                Text(arDigits(c.count), style: TextStyle(fontSize: 12, color: p.dim)),
              ],
            ),
            if (invite) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _callAction(
                      p,
                      t('موافق'),
                      filled: true,
                      onTap: () async {
                        await callAnswer(c.id, true);
                        await _join(c);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _callAction(
                      p,
                      t('لا'),
                      filled: false,
                      onTap: () async {
                        await callAnswer(c.id, false);
                        await _pollCalls();
                      },
                    ),
                  ),
                ],
              ),
            ] else if (!declined)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: _callAction(p, t('انضم للمكالمة'), filled: true, onTap: () => _join(c)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _callAction(Pal p, String label, {required bool filled, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 32,
        decoration: BoxDecoration(
          color: filled ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: filled ? p.accent : p.line(.14)),
        ),
        child: Center(
          child: Text(label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: filled ? p.onAccent : p.text,
              )),
        ),
      ),
    );
  }

  Future<void> _join(WaitingCall c) async {
    final card = callCards.value.isEmpty ? null : callCards.value.first;
    final entry = await callToken(c.id);
    if (!mounted) return;
    if (entry == null) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CallPage(
        roomId: c.id,
        kind: c.kind,
        title: c.ownerName.isEmpty ? t('مكالمة') : c.ownerName,
        isOwner: c.mine,
        cardCode: c.mine ? card?.code : null,
        entry: entry,
      ),
    ));
    _pollCalls();
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() => _busy = true);
    // Whatever happens below, the spinner ends: a page that spins for ever is
    // worse than a page that says it could not load.
    try {
      // The gender is recorded against the verified account the first time the
      // chat opens, and the server refuses to change it after that.
      var bound = 'ok';
      final mine = userGender;
      if (mine.isNotEmpty) {
        bound = await bindGenderOnServer(mine)
            .timeout(const Duration(seconds: 12), onTimeout: () => 'error');
      }
      // The record carries the gender too, so other people's pages can find
      // this person. A launch publish without a usable token is repaired here.
      if (bound == 'ok') publishPublicCopy();
      final friends = await fetchFriends();
      if (friends.ok) applyFriends(friends);
      var feed = await fetchChatPeople();
      // One more try before saying it failed: the first call of a session is
      // the one most likely to meet a cold start.
      if (!feed.ok && feed.error == 'offline') {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        feed = await fetchChatPeople();
      }
      if (!mounted) return;
      setState(() {
        _feed = bound == 'locked'
            ? const ChatFeed(error: 'locked')
            : feed.error == 'no_gender' && bound == 'off'
            ? const ChatFeed(error: 'no_gender')
            : feed;
        _busy = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feed = const ChatFeed(error: 'offline');
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final feed = _feed;
    return Column(
      children: [
        for (final c in _waiting) _callCard(p, c),
        if (widget.chrome)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Row(
              children: [
                Text(
                  t('دردشات'),
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
              ],
            ),
          ),
        // Who asked him, waiting on an answer. A refusal is only ever said to
        // him: the one who asked is never told.
        ValueListenableBuilder<Map<String, String>>(
          valueListenable: friendState,
          builder: (c, states, _) {
            final asked = states.entries
                .where((e) => e.value == 'asked-me')
                .map((e) => e.key)
                .toSet();
            if (asked.isEmpty || feed == null) return const SizedBox.shrink();
            final people = feed.people
                .where((p) => asked.contains(p.id))
                .toList();
            if (people.isEmpty) return const SizedBox.shrink();
            return _requests(people, p);
          },
        ),
        Expanded(
          child: feed == null
              ? const Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : feed.ok
              ? _list(feed, p)
              : _note(feed, p),
        ),
      ],
    );
  }

  /// Nobody else registered is a real answer, and it leaves the page empty.
  Widget _list(ChatFeed feed, Pal p) {
    if (feed.people.isEmpty) return const SizedBox.shrink();
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: feed.people.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (_, i) => ChatPersonCard(
        person: feed.people[i],
        gender: feed.gender,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatThreadPage(
              person: feed.people[i],
              gender: feed.gender,
              live: true,
            ),
          ),
        ),
      ),
    );
  }

  /// The people who asked him and are waiting: one row, accept or refuse.
  Widget _requests(List<ChatPerson> people, Pal p) {
    final gold = socialGold(p);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('طلبات الصداقة'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: socialMuted(p),
            ),
          ),
          const SizedBox(height: 6),
          for (final person in people) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: gold.withValues(alpha: .28)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                  ),
                  _answerButton(p, person, true),
                  const SizedBox(width: 6),
                  _answerButton(p, person, false),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _answerButton(Pal p, ChatPerson person, bool accept) {
    final gold = socialGold(p);
    return GestureDetector(
      onTap: () async {
        final state = await answerFriend(person.id, accept: accept);
        if (!mounted) return;
        if (state.isEmpty) return;
        friendState.value = <String, String>{
          ...friendState.value,
          person.id: accept ? 'friends' : '',
        };
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: accept ? gold : Colors.transparent,
          border: Border.all(color: accept ? gold : p.line(.20)),
        ),
        child: Text(
          accept ? t('قبول') : t('رفض'),
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w800,
            color: accept ? const Color(0xFF2A1B00) : socialMuted(p),
          ),
        ),
      ),
    );
  }

  Widget _note(ChatFeed feed, Pal p) {
    final line = switch (feed.error) {
      'no_token' => t('مش قادرين نتأكد من حساب جوجل، سجّل دخول تاني'),
      'no_gender' => t('جنسك مش متسجل عندنا، كمّل بروفايلك الأول'),
      'locked' => t('الجنس المسجل على حسابك غير اللي في البروفايل'),
      _ => t('مش قادرين نجيب الناس دلوقتي، جرب تاني'),
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.wifi_off_rounded, size: 26, color: socialMuted(p)),
            const SizedBox(height: 10),
            Text(
              line,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.7, color: p.text2),
            ),
            if (widget.preview == null) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy ? null : _load,
                child: Text(t('جرب تاني')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One person: a rounded card with his picture on the right, his name, his
/// gender mark, his flag and nationality, and the bio from his profile.
class ChatPersonCard extends StatelessWidget {
  const ChatPersonCard({
    super.key,
    required this.person,
    required this.gender,
    this.onTap,
  });

  final ChatPerson person;

  /// Opens the conversation with this person.
  final VoidCallback? onTap;

  /// The reader's own gender, which is also this person's: the server sends no
  /// one of the other gender.
  final String gender;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final male = gender != 'female';
    final nation = countryLabel(person.country);
    final flag = flagEmoji(person.cc);
    final presence = presenceLine(person);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line(.10)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Face(person: person, p: p),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                      const SizedBox(width: 5),
                      Icon(
                        male ? Icons.male_rounded : Icons.female_rounded,
                        size: 15,
                        color: male
                            ? const Color(0xFF3B82F6)
                            : const Color(0xFFEC4899),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  // Age and country on one line: both are short, and the
                  // country keeps the room it needs.
                  Row(
                    children: [
                      if (person.age > 0) ...[
                        Text(
                          tp('{n} سنة', {'n': arDigits(person.age)}),
                          style: TextStyle(fontSize: 11, color: socialMuted(p)),
                        ),
                        const SizedBox(width: 7),
                      ],
                      if (flag.isNotEmpty) ...[
                        _Flag(cc: person.cc, emoji: flag),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        child: Text(
                          nation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: socialMuted(p)),
                        ),
                      ),
                    ],
                  ),
                  // Last seen gets a line of its own: it is the longest of the
                  // small lines, and squeezing it in beside the country cut the
                  // time off the end of it.
                  if (presence.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        _PresenceDot(online: person.online, p: p),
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
                  if (person.bio.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      person.bio,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.6,
                        color: p.text2,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            _FriendButton(person: person, p: p),
          ],
        ),
      ),
    );
  }
}

/// Where this person stands with him, as one small button: add, asked, or
/// friends. A request that is refused leaves no trace on the other side,
/// because the server never tells the one who asked.
class _FriendButton extends StatelessWidget {
  const _FriendButton({required this.person, required this.p});

  final ChatPerson person;
  final Pal p;

  @override
  Widget build(BuildContext context) {
    final gold = socialGold(p);
    return ValueListenableBuilder<Map<String, String>>(
      valueListenable: friendState,
      builder: (c, states, _) {
        final state = states[person.id] ?? '';
        if (state == 'friends') {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.how_to_reg_rounded, size: 14, color: gold),
              const SizedBox(width: 4),
              Text(t('صديق'), style: TextStyle(fontSize: 10.5, color: gold)),
            ],
          );
        }
        if (state == 'asked') {
          return Text(
            t('طلب مرسل'),
            style: TextStyle(fontSize: 10.5, color: socialMuted(p)),
          );
        }
        final accept = state == 'asked-me';
        return GestureDetector(
          onTap: () async {
            if (accept) {
              final r = await answerFriend(person.id, accept: true);
              if (r.isEmpty) return;
              friendState.value = <String, String>{
                ...friendState.value,
                person.id: 'friends',
              };
              return;
            }
            final r = await askFriend(person.id);
            if (r.isEmpty) return;
            friendState.value = <String, String>{
              ...friendState.value,
              person.id: r == 'friends' ? 'friends' : 'asked',
            };
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: accept ? gold : Colors.transparent,
              border: Border.all(
                color: accept ? gold : gold.withValues(alpha: .55),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  accept ? Icons.check_rounded : Icons.person_add_alt_1_rounded,
                  size: 13,
                  color: accept ? const Color(0xFF2A1B00) : gold,
                ),
                const SizedBox(width: 4),
                Text(
                  accept ? t('قبول') : t('إضافة'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: accept ? const Color(0xFF2A1B00) : gold,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// His picture, or his initials when there is none: a 48 pixel circle, so the
/// card stays the same height either way.
class _Face extends StatelessWidget {
  const _Face({required this.person, required this.p});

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
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.accent.withValues(alpha: .16),
        border: Border.all(color: p.accent.withValues(alpha: .35)),
      ),
      child: Text(
        initials.isEmpty ? '؟' : initials,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          color: p.accent,
        ),
      ),
    );
    if (!person.photo) return fallback;
    return ClipOval(
      child: Image.network(
        person.photoUrl,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

/// The country's flag, from the app's own set so it looks the same on every
/// phone. The emoji is the fallback for a country the set does not carry.
class _Flag extends StatelessWidget {
  const _Flag({required this.cc, required this.emoji});

  final String cc;
  final String emoji;

  @override
  Widget build(BuildContext context) {
    final code = cc.trim().toLowerCase();
    if (code.length != 2) {
      return Text(emoji, style: const TextStyle(fontSize: 12.5));
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(2.5),
      child: Image.asset(
        'assets/flags/$code.png',
        width: 20,
        height: 14,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) =>
            Text(emoji, style: const TextStyle(fontSize: 12.5)),
      ),
    );
  }
}

/// The little light beside «متصل»: green while he is here, a hollow grey ring
/// when he is not. Nothing at all when he hides his last seen.
class _PresenceDot extends StatelessWidget {
  const _PresenceDot({required this.online, required this.p});

  final bool online;
  final Pal p;

  @override
  Widget build(BuildContext context) => Container(
    width: 7,
    height: 7,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: online ? const Color(0xFF34D399) : Colors.transparent,
      border: online
          ? null
          : Border.all(color: socialMuted(p).withValues(alpha: .55), width: 1),
    ),
  );
}
