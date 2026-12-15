/// A duel is two phones on the same questions at the same moment. Each one
/// answers on his own and nobody waits for the other: the questions are synced
/// and the answers are not, and the only thing that ends the round is the
/// clock. This file holds the numbers and the little bits both sides need; the
/// screens are in duel_pages.dart and the room itself is a Durable Object.
library;

import 'dart:math' as math;

import 'coins_pill.dart';
import 'quiz_data.dart';

/// How long each question stays up. Same as a solo round.
const int kDuelSeconds = 10;

/// How many questions a duel holds. The clock for the whole duel is this times
/// kDuelSeconds, and it is the clock, not the players, that ends it.
const int kDuelQuestions = 10;

/// How long a room waits for the friend before it closes. The room server holds
/// the same five minutes (ROOM_WAIT_MS in profile-worker/worker.js) and hands
/// the exact end back over /state, so the countdown on the screen is the room's
/// own clock and not a guess.
const int kDuelWaitSeconds = 5 * 60;

/// How long a seat is held when a player drops in the middle of the round.
const int kDuelGraceSeconds = 60;

/// One room's questions: [count] for each player, drawn at random from the
/// whole bank, with no question in both lists. A fresh random every room, so
/// two rooms never line up the same way; the two players never share a
/// question.
(List<QuizQuestion>, List<QuizQuestion>) drawDuelPair(
  List<QuizQuestion> bank,
  int count, {
  math.Random? rng,
}) {
  final pool = [...bank]..shuffle(rng ?? math.Random.secure());
  final mine = pool.take(count).toList();
  var theirs = pool.skip(count).take(count).toList();
  // A bank smaller than two rounds: both play the same ten rather than
  // opening a room with nothing in it.
  if (theirs.isEmpty) theirs = [...mine];
  return (mine, theirs);
}

/// What a finished duel pays its own player: every right answer is worth the
/// same thirty points and ten coins a solo round pays, win or lose. Called once
/// by each phone at the end of the round, for the answers it got right.
void creditDuel(int rightAnswers) {
  if (rightAnswers <= 0) return;
  addQuizScore(rightAnswers * kPointsPerRight);
  coinBalance.value += rightAnswers * kCoinsPerRight;
}

/// No 0/O/1/I: the code gets typed by hand and read off a screen.
const String _kCodeLetters = '23456789ABCDEFGHJKLMNPQRSTUVWXYZ';

String newDuelCode([math.Random? rng]) {
  final r = rng ?? math.Random.secure();
  return List<String>.generate(
    6,
    (_) => _kCodeLetters[r.nextInt(_kCodeLetters.length)],
  ).join();
}

/// The link a friend opens. The app already claims /open on this host, so the
/// link lands in the app, and a phone without it still gets a page that shows
/// the code to type.
String duelLink(String code) => 'https://ghonim-dml.pages.dev/open?d=$code';

/// A code as it is typed: upper case, and anything that is not a letter or a
/// digit is dropped.
String cleanDuelCode(String raw) =>
    raw.toUpperCase().replaceAll(RegExp(r'[^0-9A-Z]'), '');

bool isDuelCode(String raw) => cleanDuelCode(raw).length == 6;
