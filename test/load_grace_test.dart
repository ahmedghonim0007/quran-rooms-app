import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/player.dart';

/// The row must never say the connection failed while the file is still on its
/// way: a load that is slow is adopted, not failed.
void main() {
  test('a slow load is adopted and finishes without an error', () async {
    var adopted = 0;
    var finished = false;
    var failed = false;
    final slow = Future<void>.delayed(const Duration(milliseconds: 300));
    final grace = await awaitLoadGrace<void>(
      slow,
      const Duration(milliseconds: 50),
      (f) {
        adopted++;
        f.then((_) => finished = true).catchError((Object e) => failed = true);
      },
    );
    expect(grace, LoadGrace.pending, reason: 'past the ceiling, not a failure');
    expect(adopted, 1);
    expect(finished, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(finished, isTrue, reason: 'the adopted load finished on its own');
    expect(failed, isFalse, reason: 'no error was raised while it was loading');
  });

  test('a load that opens inside the ceiling is simply ready', () async {
    var adopted = 0;
    final grace = await awaitLoadGrace<void>(
      Future<void>.value(),
      const Duration(seconds: 1),
      (_) => adopted++,
    );
    expect(grace, LoadGrace.ready);
    expect(adopted, 0);
  });

  test('a load that fails at once still fails, so the next source is tried',
      () async {
    var adopted = 0;
    await expectLater(
      awaitLoadGrace<void>(
        Future<void>.error(StateError('http 404')),
        const Duration(seconds: 1),
        (_) => adopted++,
      ),
      throwsA(isA<StateError>()),
    );
    expect(adopted, 0, reason: 'a real error is not adopted as a slow load');
  });
}
