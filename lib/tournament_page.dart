import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop, IconBox;
import 'theme.dart';

/// The cup is a tournament, and the tournament is not open yet: he wants to see
/// it before anyone can register, so registration sits behind this flag. The
/// size is the number of players who get in; the bracket rounds up to the next
/// power of two and the extra places are byes in the first round.
const bool kTournamentOpen = false;
const int kTournamentSize = 48;

/// A pair in a round: two names, or one name and a bye.
class Match {
  const Match(this.a, this.b);
  final String a;
  final String? b;
  bool get bye => b == null;
}

/// One round of the cup.
class CupRound {
  const CupRound(this.name, this.matches);
  final String name;
  final List<Match> matches;
}

/// The rounds, named the way a cup is named here, from the first round down to
/// the final. The names follow the number of players left, so a 48-player cup
/// that rounds up to 64 starts at «دور الـ٦٤» and ends at «النهائي».
List<CupRound> buildCup(List<String> players, {math.Random? random}) {
  final r = random ?? math.Random();
  var seeded = List<String>.of(players)..shuffle(r);
  // A cup is a power of two: the places above the number who registered are
  // byes in the first round, so 48 players start in a round of 64.
  var size = 1;
  while (size < seeded.length) {
    size *= 2;
  }
  seeded = [...seeded, ...List<String>.filled(size - seeded.length, '')];
  var left = seeded.where((e) => e.isNotEmpty).toList();
  final rounds = <CupRound>[];
  final met = <String>{};
  var first = true;
  while (left.length > 1) {
    final pairs = <Match>[];
    final next = <String>[];
    if (first) {
      // The first round carries the byes, so the places above the number who
      // registered do not play anybody.
      for (int i = 0; i < seeded.length; i += 2) {
        if (seeded[i].isEmpty) {
          pairs.add(Match(seeded[i + 1], null));
          next.add(seeded[i + 1]);
        } else if (seeded[i + 1].isEmpty) {
          pairs.add(Match(seeded[i], null));
          next.add(seeded[i]);
        } else {
          pairs.add(Match(seeded[i], seeded[i + 1]));
          met.add(_key(seeded[i], seeded[i + 1]));
          next.add(seeded[i]);
        }
      }
      first = false;
    } else if (left.length <= 8) {
      // The late rounds are allowed to bring two who already met back together.
      for (int i = 0; i < left.length; i += 2) {
        if (i + 1 >= left.length) {
          pairs.add(Match(left[i], null));
          next.add(left[i]);
        } else {
          pairs.add(Match(left[i], left[i + 1]));
          next.add(left[i]);
        }
      }
    } else {
      for (final m in pairWithoutRematch(left, met)) {
        pairs.add(m);
        next.add(m.a);
      }
    }
    // The first round is named for the bracket (48 players start in a round of
    // 64); every round after it is named for the players still in.
    rounds.add(CupRound(_roundName(rounds.isEmpty ? seeded.length : left.length), pairs));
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
/// is possible: he asked that nobody meets the same person twice until the late
/// rounds, where meeting again is allowed.
List<Match> pairWithoutRematch(List<String> players, Set<String> met) {
  final pool = List<String>.of(players);
  final out = <Match>[];
  while (pool.length > 1) {
    final a = pool.removeAt(0);
    var pick = -1;
    for (int i = 0; i < pool.length; i++) {
      if (!met.contains(_key(a, pool[i]))) {
        pick = i;
        break;
      }
    }
    if (pick < 0) pick = 0; // Everyone left has met him: the late rounds.
    final b = pool.removeAt(pick);
    met.add(_key(a, b));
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
  late final List<CupRound> _rounds = buildCup(samplePlayers(kTournamentSize));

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
                    for (final m in r.matches.take(8)) _MatchLine(m: m),
                    if (r.matches.length > 8)
                      Padding(
                        padding: const EdgeInsets.only(top: 2, bottom: 6),
                        child: Text('+ ${_ar(r.matches.length - 8)} ${t('مباراة')}',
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

class _MatchLine extends StatelessWidget {
  const _MatchLine({required this.m});
  final Match m;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: Color.alphaBlend(p.text.withValues(alpha: .035), p.bg),
        border: Border.all(color: p.line(.08)),
      ),
      child: Row(children: [
        Expanded(
          child: Text(m.a,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text)),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(m.bye ? t('بلا مقابل') : '×',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.dim)),
        ),
        Expanded(
          child: Text(m.b ?? '—',
              maxLines: 1,
              textAlign: TextAlign.end,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text2)),
        ),
      ]),
    );
  }
}

/// Sample players for the shape of the cup. Same names as the board so the two
/// screens read as one app.
List<String> samplePlayers(int n) {
  const base = <String>[
    'أحمد م.', 'سارة ع.', 'يوسف ح.', 'مريم ط.', 'عبد الله ك.', 'نور ص.',
    'خالد ر.', 'فاطمة س.', 'محمد أ.', 'هبة ن.', 'إبراهيم ف.', 'آية ج.',
    'عمر ب.', 'زينب ل.', 'مصطفى و.', 'رقية د.', 'طارق م.', 'سلمى ي.',
    'حسن ع.', 'دعاء ق.', 'كريم ش.', 'أمينة ه.', 'سامي ر.', 'ليلى ت.',
    'ياسين ع.', 'شيماء ب.', 'أنس ك.', 'هدى م.', 'زياد ف.', 'ملك س.',
    'باسم ط.', 'جنى أ.', 'رامي ن.', 'سندس ح.', 'وليد ص.', 'فرح د.',
    'نادر ع.', 'إيمان و.', 'سيف ر.', 'لمى ج.', 'عادل م.', 'بسمة ل.',
    'حمزة ق.', 'رشا ب.', 'تامر س.', 'غادة ن.', 'عمرو ي.', 'نسرين ف.',
  ];
  final out = <String>[];
  for (int i = 0; i < n; i++) {
    out.add('${base[i % base.length]}${i >= base.length ? ' ${_ar(i + 1)}' : ''}');
  }
  return out;
}

String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
