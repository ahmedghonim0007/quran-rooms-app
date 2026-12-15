import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/call_cards.dart';
import 'package:quran_rooms/coins_pill.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Buying a card takes its coins and makes a code; the card keeps what is left
/// of it until the last minute is spent.
void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    callCards.value = <OwnedCard>[];
    coinBalance.value = 0;
  });

  test('the six tiers go up in price and down in price per minute', () {
    expect(kCallCards.map((c) => c.minutes).toList(), [5, 10, 15, 30, 60, 120]);
    for (var i = 1; i < kCallCards.length; i++) {
      expect(kCallCards[i].price, greaterThan(kCallCards[i - 1].price));
      // A longer card is always the better buy by the minute.
      final before = kCallCards[i - 1].price / kCallCards[i - 1].minutes;
      final now = kCallCards[i].price / kCallCards[i].minutes;
      expect(now, lessThan(before));
    }
    // ignore: avoid_print
    print(
      'CARDS ${kCallCards.map((c) => '${c.minutes}m=${c.price}').join(' ')}',
    );
  });

  test('a purchase takes the coins and hands back a code', () {
    coinBalance.value = 400;
    final card = addIssuedCard(callCardById('m5')!, 'K7QM-2XPD');
    expect(card, isNotNull);
    expect(card!.left, 5);
    expect(card.minutes, 5);
    expect(
      RegExp(r'^[2-9A-HJ-NP-Z]{4}-[2-9A-HJ-NP-Z]{4}$').hasMatch(card.code),
      isTrue,
    );
    expect(coinBalance.value, 100);
    expect(callCards.value.length, 1);

    // Not enough coins: nothing bought, nothing taken.
    final none = addIssuedCard(callCardById('m120')!, 'AAAA-BBBB');
    expect(none, isNull);
    expect(coinBalance.value, 100);
    expect(callCards.value.length, 1);
  });

  test('minutes come off the card, and the card goes when they run out', () {
    coinBalance.value = 1000;
    final card = addIssuedCard(callCardById('m15')!, 'R4TN-9BWH')!;
    spendCallMinutes(card.code, 10);
    expect(callCards.value.single.left, 5);
    spendCallMinutes(card.code, 5);
    expect(callCards.value, isEmpty);
  });

  test('a card survives a reload with its code and minutes', () async {
    final prefs = await SharedPreferences.getInstance();
    coinBalance.value = 5000;
    final card = addIssuedCard(callCardById('m30')!, 'ZZZZ-2222', prefs: prefs)!;
    spendCallMinutes(card.code, 12, prefs: prefs);

    callCards.value = <OwnedCard>[];
    loadCallCards(prefs);
    expect(callCards.value.single.code, card.code);
    expect(callCards.value.single.left, 18);
    expect(callCards.value.single.id, 'm30');
  });
}
