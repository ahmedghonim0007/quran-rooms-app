import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'duel_net.dart' show DuelNet;

/// Call cards: minutes he can spend on a call, bought with coins.
///
/// The store side only. The call itself (LiveKit) belongs to the chat app and
/// is not built yet; what exists here is the card, its price, the code it comes
/// with, and the minutes left on it.
class CallCard {
  const CallCard({
    required this.id,
    required this.minutes,
    required this.name,
    required this.price,
    required this.top,
    required this.bottom,
    required this.ink,
  });

  final String id;
  final int minutes;
  final String name;
  final int price;

  /// The card's own two colours, so the six tiers read apart at a glance.
  final Color top;
  final Color bottom;

  /// The colour of the text and the number on the card.
  final Color ink;
}

/// Cheapest first. The store shows them the other way round: the longest card
/// at the top, the five-minute one at the bottom.
///
/// Prices come off the coins the app already pays: ten coins for a right
/// answer, so a perfect ten-question round is 100. A help is 200 to 1,000. A
/// card is worth more than a help, and a longer card is always cheaper by the
/// minute than a shorter one, which is what makes the top of the list the
/// better buy.
const List<CallCard> kCallCards = <CallCard>[
  CallCard(
    id: 'm5',
    minutes: 5,
    name: '٥ دقايق',
    price: 300,
    top: Color(0xFF3A4A46),
    bottom: Color(0xFF22302D),
    ink: Color(0xFFBFD6CD),
  ),
  CallCard(
    id: 'm10',
    minutes: 10,
    name: '١٠ دقايق',
    price: 550,
    top: Color(0xFF2F4E57),
    bottom: Color(0xFF1C3138),
    ink: Color(0xFFAED9E2),
  ),
  CallCard(
    id: 'm15',
    minutes: 15,
    name: '١٥ دقيقة',
    price: 800,
    top: Color(0xFF2E4363),
    bottom: Color(0xFF1B2A40),
    ink: Color(0xFFB4C9EC),
  ),
  CallCard(
    id: 'm30',
    minutes: 30,
    name: '٣٠ دقيقة',
    price: 1500,
    top: Color(0xFF453461),
    bottom: Color(0xFF2A1F3C),
    ink: Color(0xFFD2C0F0),
  ),
  CallCard(
    id: 'm60',
    minutes: 60,
    name: 'ساعة',
    price: 2800,
    top: Color(0xFF5E3540),
    bottom: Color(0xFF3A1F27),
    ink: Color(0xFFF0BFBF),
  ),
  CallCard(
    id: 'm120',
    minutes: 120,
    name: 'ساعتين',
    price: 5200,
    top: Color(0xFF6A5127),
    bottom: Color(0xFF3E2F14),
    ink: Color(0xFFF6DEA6),
  ),
];

CallCard? callCardById(String id) {
  for (final c in kCallCards) {
    if (c.id == id) return c;
  }
  return null;
}

/// One card he owns: its code, how many minutes it came with, and what is left.
class OwnedCard {
  const OwnedCard({
    required this.code,
    required this.id,
    required this.minutes,
    required this.left,
    required this.at,
    this.leftSec = 0,
  });

  final String code;
  final String id;
  final int minutes;
  final int left;

  /// What is left of the card, to the second. A minute is 60 of these, so a
  /// call that lasts 61 seconds takes 61 seconds off the card and never a
  /// rounded-up minute. Zero means the card has not been touched yet, and the
  /// minutes above are the truth.
  final int leftSec;

  final int at;

  /// The card's remaining time in seconds.
  int get secondsLeft => leftSec > 0 ? leftSec : left * 60;

  CallCard? get tier => callCardById(id);

  OwnedCard copyWith({int? left, int? leftSec}) => OwnedCard(
    code: code,
    id: id,
    minutes: minutes,
    left: left ?? this.left,
    at: at,
    leftSec: leftSec ?? this.leftSec,
  );

  Map<String, dynamic> toJson() => {
    'code': code,
    'id': id,
    'minutes': minutes,
    'left': left,
    'leftSec': leftSec,
    'at': at,
  };

  static OwnedCard? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final code = '${raw['code'] ?? ''}';
    final id = '${raw['id'] ?? ''}';
    final minutes = (raw['minutes'] as num?)?.toInt() ?? 0;
    final left = (raw['left'] as num?)?.toInt() ?? minutes;
    if (code.isEmpty || id.isEmpty || minutes <= 0) return null;
    return OwnedCard(
      code: code,
      id: id,
      minutes: minutes,
      left: left,
      at: (raw['at'] as num?)?.toInt() ?? 0,
      leftSec: (raw['leftSec'] as num?)?.toInt() ?? 0,
    );
  }
}

/// The cards he owns, newest first. Read at startup, written on every change.
final ValueNotifier<List<OwnedCard>> callCards = ValueNotifier<List<OwnedCard>>(
  <OwnedCard>[],
);

/// مؤقت: المكالمة بتعدّي من غير كارت لحد ما نظام الكروت والأكواد يخلص.
/// أحمد طلب إنه يجرّب الاتصال والرنة فورًا، والكارت شرط أساسي عنده في الآخر —
/// فأول ما الكروت تخلص، غيّر القيمة دي لـfalse وشرط الكارت بيرجع زي ما كان.
const bool kFreeCallUntilCards = false;

const String kCallCardsKey = 'call_cards';

/// No 0/O/1/I: the code gets typed by hand and read off a screen.
const String _kCodeLetters = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

/// A card code: eight letters in two groups, like a room code but longer.
String newCardCode([math.Random? rng]) {
  final r = rng ?? math.Random.secure();
  final s = List<String>.generate(
    8,
    (_) => _kCodeLetters[r.nextInt(_kCodeLetters.length)],
  ).join();
  return '${s.substring(0, 4)}-${s.substring(4)}';
}

void loadCallCards(dynamic prefs) {
  try {
    final raw = prefs?.getString(kCallCardsKey) as String?;
    if (raw == null || raw.isEmpty) return;
    final list = (jsonDecode(raw) as List)
        .map(OwnedCard.fromJson)
        .whereType<OwnedCard>()
        .toList();
    callCards.value = list;
  } catch (_) {
    // A phone that cannot read its own storage starts with no cards.
  }
}

void saveCallCards(dynamic prefs) {
  try {
    prefs?.setString(
      kCallCardsKey,
      jsonEncode([for (final c in callCards.value) c.toJson()]),
    );
  } catch (_) {}
}

/// What is left of the app's own allowance of call minutes this month, and
/// when it resets. Comes from the server, never from the phone.
class CardPoolState {
  const CardPoolState({
    required this.left,
    required this.total,
    required this.renewsAt,
    this.participants = 2,
  });

  /// Participant-minutes left this month: the provider counts every person on
  /// the call, so a card of N minutes costs N × [participants].
  final int left;
  final int total;
  final DateTime renewsAt;
  final int participants;

  /// What a card of [minutes] would take from the pool.
  int costOf(int minutes) => minutes * participants;
}

/// Reads the pool. Null when the server cannot be reached, and the store then
/// says so instead of selling a card it cannot honour.
Future<CardPoolState?> fetchCardPool() async {
  final client = HttpClient();
  try {
    final req = await client.getUrl(
      Uri.parse('${DuelNet.base}/api/cards/pool'),
    );
    final res = await req.close();
    if (res.statusCode != 200) return null;
    final body = await res.transform(utf8.decoder).join();
    final m = jsonDecode(body) as Map;
    final renews = DateTime.tryParse('${m['renewsAt'] ?? ''}');
    return CardPoolState(
      left: (m['left'] as num?)?.toInt() ?? 0,
      total: (m['total'] as num?)?.toInt() ?? 0,
      participants: (m['participants'] as num?)?.toInt() ?? 2,
      renewsAt: (renews ?? DateTime.now()).toLocal(),
    );
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// Asks the server for a card code. The pool is checked and the minutes are
/// taken there; the code that comes back is the card. Null means no card: the
/// pool is empty, or the server could not be reached.
Future<String?> issueCardCode(int minutes) async {
  final client = HttpClient();
  try {
    final req = await client.postUrl(
      Uri.parse('${DuelNet.base}/api/cards/issue'),
    );
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({'minutes': minutes}));
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    if (res.statusCode != 200) return null;
    final issued = (jsonDecode(body) as Map)['issued'];
    final code = issued is Map ? '${issued['code'] ?? ''}' : '';
    return code.isEmpty ? null : code;
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// يستبدل كود كارت بدقايقه. السيرفر هو اللي بيقرر: الكود موجود؟ اتستخدم قبل
/// كده؟ وبيرجّع عدد الدقايق اللي الكود شايلها. بيرجّع null لو الكود مش صالح.
Future<Map<String, dynamic>?> redeemCardCode(String code) async {
  final client = HttpClient();
  try {
    final req = await client.postUrl(
      Uri.parse('${DuelNet.base}/api/cards/redeem'),
    );
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({'code': code}));
    final res = await req.close();
    final body = await res.transform(utf8.decoder).join();
    final m = jsonDecode(body);
    if (m is! Map) return null;
    if (res.statusCode != 200) {
      return {'error': '${m['error'] ?? 'code'}'};
    }
    return {
      'minutes': (m['minutes'] as num?)?.toInt() ?? 0,
      'code': '${m['code'] ?? code}',
    };
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// Puts a card he redeemed into his own list, with the minutes the server said.
OwnedCard? addRedeemedCard(int minutes, String code, {dynamic prefs}) {
  if (minutes <= 0) return null;
  final card = OwnedCard(
    code: code,
    id: 'redeemed',
    minutes: minutes,
    left: minutes,
    at: DateTime.now().millisecondsSinceEpoch,
  );
  callCards.value = [card, ...callCards.value];
  saveCallCards(prefs);
  return card;
}

/// Puts a card the server issued into his own list, and takes its coins. The
/// coins only move once the server has said yes.
OwnedCard? addIssuedCard(CallCard tier, String code, {dynamic prefs}) {
  if (coinBalance.value < tier.price) return null;
  coinBalance.value -= tier.price;
  final card = OwnedCard(
    code: code,
    id: tier.id,
    minutes: tier.minutes,
    left: tier.minutes,
    at: DateTime.now().millisecondsSinceEpoch,
  );
  callCards.value = [card, ...callCards.value];
  saveCallCards(prefs);
  return card;
}

/// Spends minutes off a card. When the last minute goes the card is spent and
/// drops out of the list; until then it keeps what is left of it.
void spendCallMinutes(String code, int minutes, {dynamic prefs}) {
  if (minutes <= 0) return;
  final out = <OwnedCard>[];
  for (final c in callCards.value) {
    if (c.code != code) {
      out.add(c);
      continue;
    }
    final left = c.left - minutes;
    if (left > 0) out.add(c.copyWith(left: left));
  }
  callCards.value = out;
  saveCallCards(prefs);
}

/// Takes the seconds a call really used off one card. Nothing is rounded: a
/// card that says ٦٠ دقيقة gives 3600 seconds, and a call that lasts a minute
/// and a second costs 61 of them.
void spendCallSeconds(String code, int seconds, {dynamic prefs}) {
  if (seconds <= 0) return;
  final out = <OwnedCard>[];
  for (final c in callCards.value) {
    if (c.code != code) {
      out.add(c);
      continue;
    }
    final left = c.secondsLeft - seconds;
    if (left > 0) out.add(c.copyWith(leftSec: left, left: left ~/ 60));
  }
  callCards.value = out;
  saveCallCards(prefs);
}
