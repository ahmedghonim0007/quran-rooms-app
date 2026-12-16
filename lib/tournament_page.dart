import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop, IconBox, countryWithFlag;
import 'theme.dart';

/// The cup is a tournament, and the tournament is not open yet: he wants to see
/// it before anyone can register, so registration sits behind this flag. The
/// size is the number of players who get in; the bracket rounds up to the next
/// power of two and the extra places are byes in the first round.
const bool kTournamentOpen = false;
const int kTournamentSize = 48;

/// A player in the cup: the picture, the name, the age, and the country with its
/// flag, because a bracket is read as people and not as strings.
class Entrant {
  const Entrant(this.name, this.age, this.country);
  final String name;
  final int age;
  final String country;
}

/// A pair in a round: two players, or one player and a bye.
class Match {
  const Match(this.a, this.b);
  final Entrant a;
  final Entrant? b;
  bool get bye => b == null;
}

/// One round of the cup.
class CupRound {
  const CupRound(this.name, this.matches);
  final String name;
  final List<Match> matches;
}

/// The rounds, from the first round down to the final. A 48-player cup rounds
/// up to 64, so it starts at «دور الـ٦٤» with sixteen byes and ends at «النهائي».
List<CupRound> buildCup(List<Entrant> players, {math.Random? random}) {
  final r = random ?? math.Random();
  final seeded = List<Entrant>.of(players)..shuffle(r);
  var size = 1;
  while (size < seeded.length) {
    size *= 2;
  }
  final slots = <Entrant?>[...seeded, ...List<Entrant?>.filled(size - seeded.length, null)];
  var left = slots;
  final rounds = <CupRound>[];
  final met = <String>{};
  var first = true;
  while (left.whereType<Entrant>().length > 1) {
    final pairs = <Match>[];
    final next = <Entrant?>[];
    if (first) {
      // The first round carries the byes, so the places above the number who
      // registered do not play anybody.
      for (int i = 0; i < left.length; i += 2) {
        final a = left[i], b = left[i + 1];
        if (a == null && b == null) {
          continue; // Two empty places: nobody to play.
        } else if (a == null) {
          pairs.add(Match(b!, null));
          next.add(b);
        } else if (b == null) {
          pairs.add(Match(a, null));
          next.add(a);
        } else {
          pairs.add(Match(a, b));
          met.add(_key(a.name, b.name));
          next.add(a);
        }
      }
      first = false;
    } else {
      final here = left.whereType<Entrant>().toList();
      if (here.length <= 8) {
        // The late rounds are allowed to bring two who already met back together.
        for (int i = 0; i < here.length; i += 2) {
          if (i + 1 >= here.length) {
            pairs.add(Match(here[i], null));
            next.add(here[i]);
          } else {
            pairs.add(Match(here[i], here[i + 1]));
            next.add(here[i]);
          }
        }
      } else {
        for (final m in pairWithoutRematch(here, met)) {
          pairs.add(m);
          next.add(m.a);
        }
      }
    }
    rounds.add(CupRound(_roundName(rounds.isEmpty ? size : left.whereType<Entrant>().length), pairs));
    left = next;
  }
  return rounds;
}

String _roundName(int players) {
  switch (players) {
    case 2:
      return 'النهائي';
    case 4:
      return 'نصف النهائي';
    case 8:
      return 'ربع النهائي';
    default:
      return 'دور الـ${_ar(players)}';
  }
}

/// Pairs players without putting two who already met together, as long as that
/// is possible: nobody meets the same person twice until the late rounds.
List<Match> pairWithoutRematch(List<Entrant> players, Set<String> met) {
  final pool = List<Entrant>.of(players);
  final out = <Match>[];
  while (pool.length > 1) {
    final a = pool.removeAt(0);
    var pick = -1;
    for (int i = 0; i < pool.length; i++) {
      if (!met.contains(_key(a.name, pool[i].name))) {
        pick = i;
        break;
      }
    }
    if (pick < 0) pick = 0; // Everyone left has met him: the late rounds.
    final b = pool.removeAt(pick);
    met.add(_key(a.name, b.name));
    out.add(Match(a, b));
  }
  if (pool.length == 1) out.add(Match(pool.first, null));
  return out;
}

String _key(String a, String b) => a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';

class TournamentPage extends StatefulWidget {
  const TournamentPage({super.key, this.preview = true});
  final bool preview;

  @override
  State<TournamentPage> createState() => _TournamentPageState();
}

class _TournamentPageState extends State<TournamentPage> {
  late final List<CupRound> _rounds = buildCup(sampleEntrants(kTournamentSize));

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                IconBox(icon: Icons.arrow_forward_rounded, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(t('المسابقة'),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
                ),
                Icon(Icons.emoji_events_rounded, size: 22, color: gold),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: p.line(.10)),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.alphaBlend(p.text.withValues(alpha: .055), p.bg),
                          Color.alphaBlend(p.text.withValues(alpha: .015), p.bg),
                        ],
                      ),
                    ),
                    child: Column(children: [
                      Text(t('مسابقة سكون'),
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: p.text)),
                      const SizedBox(height: 8),
                      Text(
                        t('بطولة بين اللاعبين، كل واحد يلعب مع واحد، والفايز يكمّل لحد النهائي.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, height: 1.8, color: p.text2),
                      ),
                      const SizedBox(height: 16),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(_ar(0), style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: p.text)),
                        Text(' ${t('من أصل')} ${_ar(kTournamentSize)}',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.dim)),
                        const SizedBox(width: 10),
                        Text(t('مسجّل'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text2)),
                      ]),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: LinearProgressIndicator(
                          value: 0,
                          minHeight: 7,
                          backgroundColor: p.line(.10),
                          valueColor: AlwaysStoppedAnimation<Color>(gold),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: kTournamentOpen ? gold : Colors.transparent,
                          border: Border.all(color: kTournamentOpen ? Colors.transparent : p.line(.18)),
                        ),
                        child: Text(
                          kTournamentOpen ? t('سجّل في المسابقة') : t('التسجيل مقفول'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: kTournamentOpen ? const Color(0xFF2A1B00) : p.dim,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        t('بتتفتح في رمضان إن شاء الله. اللي تحت ده شكل الأدوار، بأسماء تجريبية.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 10.5, height: 1.7, color: p.dim),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  for (final r in _rounds) ...[
                    Text(t(r.name),
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.text)),
                    const SizedBox(height: 8),
                    for (final m in r.matches.take(6)) _MatchCard(m: m),
                    if (r.matches.length > 6)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: 6),
                        child: Text('+ ${_ar(r.matches.length - 6)} ${t('مباراة')}',
                            style: TextStyle(fontSize: 10.5, color: p.dim)),
                      ),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One match: a player, a cross, a player. Each side is a circle with the
/// player's picture, then his name, his age and his country with its flag.
class _MatchCard extends StatelessWidget {
  const _MatchCard({required this.m});
  final Match m;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Color.alphaBlend(p.text.withValues(alpha: .035), p.bg),
        border: Border.all(color: p.line(.08)),
      ),
      child: Row(children: [
        Expanded(child: _Side(e: m.a)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: m.bye
              ? Text(t('بلا مقابل'), style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w700, color: p.dim))
              : Text('×', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.dim)),
        ),
        Expanded(child: m.b == null ? const SizedBox.shrink() : _Side(e: m.b!, mirrored: true)),
      ]),
    );
  }
}

class _Side extends StatelessWidget {
  const _Side({required this.e, this.mirrored = false});

  final Entrant e;

  /// True for the player on the left of the card: his picture sits on his own
  /// side of the card, so the two halves are mirrors of each other.
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final face = PlayerFace(name: e.name, size: 30, ring: p.line(.20));
    final info = Expanded(
      child: Column(
        crossAxisAlignment: mirrored ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Text(e.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 2),
          Row(mainAxisAlignment: mirrored ? MainAxisAlignment.end : MainAxisAlignment.start, children: [
            Text('${_ar(e.age)} ${t('سنة')}',
                style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: p.dim)),
            const SizedBox(width: 6),
            Flexible(
              child: countryWithFlag(e.country, p, fontSize: 9.5, height: 9, weight: FontWeight.w600, color: p.dim),
            ),
          ]),
        ],
      ),
    );
    return Row(children: mirrored
        ? [info, const SizedBox(width: 8), face]
        : [face, const SizedBox(width: 8), info]);
  }
}

/// A player's picture. There are no photos yet, so the circle wears the first
/// letter of the name; the ring is the theme's hairline.
class PlayerFace extends StatelessWidget {
  const PlayerFace({super.key, required this.name, required this.size, required this.ring});
  final String name;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(p.text.withValues(alpha: .10), p.bg),
            Color.alphaBlend(p.text.withValues(alpha: .03), p.bg),
          ],
        ),
        border: Border.all(color: ring, width: 1.4),
      ),
      child: Text(
        name.isEmpty ? '؟' : name.characters.first,
        style: TextStyle(fontSize: size * .4, fontWeight: FontWeight.w900, color: p.text2),
      ),
    );
  }
}

/// Sample entrants for the shape of the cup: names, ages and countries.
List<Entrant> sampleEntrants(int n) {
  const base = <String>[
    'أحمد م.', 'سارة ع.', 'يوسف ح.', 'مريم ط.', 'عبد الله ك.', 'نور ص.',
    'خالد ر.', 'فاطمة س.', 'محمد أ.', 'هبة ن.', 'إبراهيم ف.', 'آية ج.',
    'عمر ب.', 'زينب ل.', 'مصطفى و.', 'رقية د.', 'طارق م.', 'سلمى ي.',
    'حسن ع.', 'دعاء ق.', 'كريم ش.', 'أمينة ه.', 'سامي ر.', 'ليلى ت.',
  ];
  const places = <String>[
    'مصر', 'السعودية', 'المغرب', 'الجزائر', 'الأردن', 'تونس', 'الإمارات',
    'الكويت', 'قطر', 'تركيا', 'ماليزيا', 'إندونيسيا', 'نيجيريا', 'باكستان',
    'العراق', 'سوريا', 'فلسطين', 'السودان', 'ليبيا', 'عُمان', 'البحرين',
  ];
  final out = <Entrant>[];
  for (int i = 0; i < n; i++) {
    out.add(Entrant(
      base[i % base.length] + (i >= base.length ? ' ${_ar(i + 1)}' : ''),
      17 + (i * 7) % 19,
      places[i % places.length],
    ));
  }
  return out;
}

String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
