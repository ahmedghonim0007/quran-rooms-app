import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhan_bar.dart';
import 'package:quran_rooms/adhan_plan.dart';

/// The bar must never spin for ever: when the phone says the recording did not
/// arrive, the bar says so and offers another try, and a retry asks again.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> calls;
  late Map<String, Object?> reply;

  setUp(() {
    calls = <String>[];
    reply = <String, Object?>{'active': true, 'loading': true, 'failed': false, 'playing': false, 'seekable': false, 'pos': 0, 'dur': 0, 'key': ''};
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      AdhanAlarms.ch,
      (call) async {
        calls.add(call.method);
        if (call.method == 'playback') return reply;
        return null;
      },
    );
    AdhanPreview.i.debugClear();
  });

  test('a failed load becomes a visible error, not an endless spinner', () async {
    final a = AdhanPreview.i;
    await a.start(url: 'https://example.invalid/adhan.mp3', title: 'أذان', sub: 'مؤذن', notify: false);
    // The phone says: nothing arrived.
    reply = <String, Object?>{'active': true, 'loading': false, 'failed': true, 'playing': false, 'seekable': false, 'pos': 0, 'dur': 0, 'key': 'https://example.invalid/adhan.mp3'};
    await a.readForTest();
    expect(a.failed, isTrue);
    expect(a.loading, isFalse);
    expect(a.active, isTrue, reason: 'the bar stays so the error can be read');

    // Another try asks the phone for the same recording again.
    calls.clear();
    await a.retry();
    expect(a.failed, isFalse);
    expect(a.loading, isTrue);
    expect(calls, contains('preview'));
  });

  test('a recording that arrives clears the failure', () async {
    final a = AdhanPreview.i;
    await a.start(url: 'https://example.invalid/adhan.mp3', title: 'أذان', notify: false);
    reply = <String, Object?>{'active': true, 'loading': true, 'failed': true, 'playing': false, 'seekable': false, 'pos': 0, 'dur': 0, 'key': ''};
    await a.readForTest();
    expect(a.failed, isTrue);
    reply = <String, Object?>{'active': true, 'loading': false, 'failed': false, 'playing': true, 'seekable': true, 'pos': 1200, 'dur': 232000, 'key': ''};
    await a.readForTest();
    expect(a.failed, isFalse);
    expect(a.playing, isTrue);
    expect(a.dur, const Duration(milliseconds: 232000));
  });
}
