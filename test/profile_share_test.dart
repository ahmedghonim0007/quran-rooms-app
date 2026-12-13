import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/profile_link.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The share button on «حسابي» must open the phone's own share sheet, and what
/// it carries must be his own page — the same link every time.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the system share sheet opens with his own fixed link', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    MethodCall? seen;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
      seen = call;
      return 'dev.fluttercommunity.plus/share/success';
    });
    addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null));

    await sharePublicProfile(name: 'أحمد');

    expect(seen, isNotNull, reason: 'the sheet was never asked to open');
    expect(seen!.method, 'share');
    final args = Map<String, dynamic>.from(seen!.arguments as Map);
    final text = args['text'] as String;
    final url = await publicProfileUrl();
    expect(text, contains('أحمد على سكون'));
    expect(text, contains(url));
    expect(url, startsWith('$kProfileBase/u/'));
    expect(args['subject'], isNotEmpty);
  });

  test('the page id is made once and then never changes', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final a = await publicProfileId();
    final b = await publicProfileId();
    expect(a, b);
    expect(RegExp(r'^[a-z0-9]{10}$').hasMatch(a), isTrue, reason: a);
  });

  test('a link is offered before anything was ever published', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final url = await publicProfileUrl();
    expect(url, matches(RegExp(r'^https://[^/]+/u/[a-z0-9]{10}$')));
  });
}
