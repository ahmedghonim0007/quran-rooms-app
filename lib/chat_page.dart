import 'package:flutter/material.dart';

import 'chat_people.dart';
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

  @override
  void initState() {
    super.initState();
    if (widget.preview != null) {
      _feed = widget.preview;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    if (_busy) return;
    setState(() => _busy = true);
    // The gender is recorded against the verified account the first time the
    // chat opens, and the server refuses to change it after that.
    var bound = 'ok';
    final mine = userGender;
    if (mine.isNotEmpty) bound = await bindGenderOnServer(mine);
    // The record carries the gender too, so other people's pages can find this
    // person. A launch publish that ran without a usable token is repaired here.
    if (bound == 'ok') publishPublicCopy();
    final feed = await fetchChatPeople();
    if (!mounted) return;
    setState(() {
      _feed = bound == 'locked'
          ? const ChatFeed(error: 'locked')
          : feed.error == 'no_gender' && bound == 'off'
          ? const ChatFeed(error: 'no_gender')
          : feed;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final feed = _feed;
    return Column(
      children: [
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
            Icon(Icons.wifi_off_rounded, size: 26, color: p.dim),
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
                      if (person.age > 0) ...[
                        const SizedBox(width: 4),
                        Text(
                          tp('{n} سنة', {'n': arDigits(person.age)}),
                          style: TextStyle(fontSize: 11.5, color: p.dim),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      if (presence.isNotEmpty) ...[
                        _PresenceDot(online: person.online, p: p),
                        const SizedBox(width: 5),
                        Flexible(
                          flex: 3,
                          child: Text(
                            presence,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: person.online
                                  ? const Color(0xFF34D399)
                                  : p.dim,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (flag.isNotEmpty) ...[
                        _Flag(cc: person.cc, emoji: flag),
                        const SizedBox(width: 5),
                      ],
                      Flexible(
                        flex: 2,
                        child: Text(
                          nation,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: p.dim),
                        ),
                      ),
                    ],
                  ),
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
          ],
        ),
      ),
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
          : Border.all(color: p.dim.withValues(alpha: .55), width: 1),
    ),
  );
}
