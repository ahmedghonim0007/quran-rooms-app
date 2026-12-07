import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quran_rooms/main.dart' as app;

Future<void> register(String name, String birth, String gender) async {
  final p = app.prefs!;
  await p.setString('name', name);
  await p.setString('birth', birth);
  await p.setString('gender', gender);
  await p.setString('country', 'EG');
  await p.setInt('p_ver', app.kProfileVer);
  await app.saveProfileForAccount();
}

Future<bool> signIn(String email) async {
  final p = app.prefs!;
  final keep = await app.applyAccountProfile(email);
  await p.setString('g_email', email);
  await p.setString('g_email_for', email);
  return keep;
}

Future<void> signOut() async {
  await app.prefs!.remove('g_email');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    app.prefs = await SharedPreferences.getInstance();
  });

  test('one device, several google accounts, each keeps its own profile', () async {
    // first account on a fresh device: no profile yet, so setup is correct
    expect(await signIn('ahmed@gmail.com'), isFalse);
    await register('Ahmed', '2007-07-29', 'male');
    expect(app.userName, 'Ahmed');

    await signOut();

    // second account: new, starts empty
    expect(await signIn('beta@gmail.com'), isFalse);
    expect(app.userName, isEmpty, reason: 'a new account must not inherit the other profile');
    await register('Beta', '1999-01-01', 'male');

    await signOut();

    // back to the first account: must go straight in, no register again
    expect(await signIn('ahmed@gmail.com'), isTrue);
    expect(app.userName, 'Ahmed');
    expect(app.userAge, 19);

    await signOut();

    // and the second account still works too
    expect(await signIn('beta@gmail.com'), isTrue);
    expect(app.userName, 'Beta');

    // same address typed with different capitalisation finds the same profile
    expect(await signIn('Beta@Gmail.com'), isTrue);
    expect(app.userName, 'Beta');
  });

  test('a third brand new account is asked to register, then sticks', () async {
    expect(await signIn('a@gmail.com'), isFalse);
    await register('A', '2000-02-02', 'male');
    await signOut();

    expect(await signIn('c@gmail.com'), isFalse);
    await register('C', '2001-03-03', 'male');
    await signOut();

    expect(await signIn('a@gmail.com'), isTrue);
    expect(app.userName, 'A');
    expect(await signIn('c@gmail.com'), isTrue);
    expect(app.userName, 'C');
  });

  test('device profile with no account attached is adopted on first sign-in', () async {
    final p = app.prefs!;
    await p.setString('name', 'Ahmed');
    await p.setString('birth', '2007-07-29');
    await p.setString('gender', 'male');
    await p.setString('country', 'EG');
    await p.setInt('p_ver', app.kProfileVer);

    expect(await signIn('ahmed@gmail.com'), isTrue);
    expect(app.userName, 'Ahmed');
    await signOut();
    expect(await signIn('ahmed@gmail.com'), isTrue);
  });

  test('old build that never stored the account email still keeps the profile', () async {
    final p = app.prefs!;
    await p.setString('name', 'Ahmed');
    await p.setString('birth', '2007-07-29');
    await p.setString('gender', 'male');
    await p.setString('country', 'EG');
    await p.setInt('p_ver', app.kProfileVer);
    // g_email_for is absent on devices that registered before per-account keys
    expect(await signIn('ahmed@gmail.com'), isTrue);
    await signOut();
    expect(await signIn('ahmed@gmail.com'), isTrue);
    expect(app.userName, 'Ahmed');
  });
}
