import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/qiraat.dart';

/// The catalogue rules that the screens depend on, and the redirect guard that
/// keeps a missing file from playing another reciter.
void main() {
  _voiceTests();
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the catalogue loads all twenty narrations', () async {
    final q = await Qiraat.load();
    expect(q.riwayahs.length, 20);
    expect(q.reciterCount, 215);
  });

  test('a narration with no reciters still shows, with its note', () async {
    final q = await Qiraat.load();
    final empty = q.riwayahs.where((r) => r.soon).toList();
    expect(empty.length, 4);
    for (final r in empty) {
      expect(r.note, isNotNull, reason: '${r.name} needs a note');
      expect(r.note!.trim(), isNotEmpty);
    }
    expect(empty.map((r) => r.name), contains('خلاد عن حمزة'));
  });

  test('surahs come from the reciter, never from 1 to 114', () async {
    final q = await Qiraat.load();
    final hisham = q.riwayahs.firstWhere((r) => r.id == 'hisham_an_ibn_amir');
    final d = hisham.reciters.first;
    expect(d.surahs.length, 27);
    expect(d.surahs.contains(10), isFalse, reason: 'سورة ١٠ مش عنده');
    final jammaz = q.riwayahs.firstWhere((r) => r.id == 'ibn_jammaz_an_abu_jafar');
    expect(jammaz.reciters.first.surahs.length, 11);
  });

  test('the famous names come first, then the rest by name', () async {
    final q = await Qiraat.load();
    final hafs = q.riwayahs.firstWhere((r) => r.id == 'hafs_an_asim');
    final order = hafs.ordered;
    final firstPlain = order.indexWhere((r) => !r.famous);
    expect(order.take(firstPlain).every((r) => r.famous), isTrue);
    expect(order.skip(firstPlain).any((r) => r.famous), isFalse);
  });

  test('each narration shows only the reciters its coverage needs', () async {
    final q = await Qiraat.load();
    for (final rw in q.riwayahs) {
      if (rw.soon) continue;
      final shown = rw.covering;
      expect(shown, isNotEmpty, reason: rw.name);
      final union = <int>{for (final r in rw.reciters) ...r.surahs};
      final got = <int>{for (final r in shown) ...r.surahs};
      expect(got.containsAll(union), isTrue, reason: '${rw.name} coverage must be complete');
      // and no reciter is there without adding something
      for (var i = 0; i < shown.length; i++) {
        final others = <int>{for (var j = 0; j < shown.length; j++) if (j != i) ...shown[j].surahs};
        expect(others.containsAll(union), isFalse,
            reason: '${shown[i].name} is redundant in ${rw.name}');
      }
    }
    final hafs = q.riwayahs.firstWhere((r) => r.id == 'hafs_an_asim');
    expect(hafs.covering.length, 1, reason: 'one man has the whole narration');
    expect(hafs.covering.first.surahs.length, 114);
  });

  test('a link is the base and three digits', () async {
    final q = await Qiraat.load();
    final r = q.riwayahs.first.reciters.first;
    expect(r.urlFor(1), '${r.base}001.mp3');
    expect(r.urlFor(114), '${r.base}114.mp3');
  });

  test('the redirect guard refuses another reciter, and allows the real one', () async {
    final q = await Qiraat.load();
    final hisham = q.riwayahs.firstWhere((r) => r.id == 'hisham_an_ibn_amir');
    final d = hisham.reciters.first;
    // Measured on the live servers: the missing surah 10 leaves the folder.
    final good = <String>[
      'https://server16.mp3quran.net/deban/Rewayat-Hesham-A-n-Abi-A-mer/001.mp3',
      'https://cdn.mp3quran.net/audio/ahmad-deeban/r12/001.mp3',
    ];
    final wrong = <String>[
      'https://server16.mp3quran.net/deban/Rewayat-Hesham-A-n-Abi-A-mer/010.mp3',
      'https://cdn.mp3quran.net/audio/ahmad-deeban/r12/010.mp3',
      'https://cdn.mp3quran.net/audio/muftah-saltani/r5/010.mp3',
    ];
    expect(chainOk(d, good), isTrue);
    expect(chainOk(d, wrong), isFalse);
    expect(chainOk(d, const <String>[]), isFalse);
    // A subfolder of the reciter's own server folder is not his folder either.
    expect(
      chainOk(d, const <String>[
        'https://server16.mp3quran.net/deban/Rewayat-Hesham-A-n-Abi-A-mer/001.mp3',
        'https://server16.mp3quran.net/deban/other/001.mp3',
      ]),
      isFalse,
    );
  });

  test('every reciter carries the folder his links really resolve to', () async {
    final q = await Qiraat.load();
    for (final rw in q.riwayahs) {
      for (final r in rw.reciters) {
        expect(r.cdnDir, endsWith('/'), reason: r.name);
        expect(folderOf(r.base), isNotEmpty, reason: r.name);
      }
    }
  });
}

void _voiceTests() {
  test('one man is one row, with his recordings inside', () async {
    final q = await Qiraat.load();
    final hafs = q.riwayahs.firstWhere((r) => r.id == 'hafs_an_asim');
    final voices = hafs.voices;
    // Fewer people than recordings: 165 recordings, but the ones with a مجود
    // or a معلم are one man with a choice.
    expect(voices.length, lessThan(hafs.reciters.length));
    final minsh = voices.firstWhere((v) => v.name == 'محمد صديق المنشاوي');
    expect(minsh.variants.length, 3);
    expect(minsh.styles, ['مرتل', 'مجود', 'مصحف معلم']);
    final basit = voices.firstWhere((v) => v.name == 'عبدالباسط عبدالصمد');
    expect(basit.variants.length, 2);
    // Two complete takes of one style stay one man, with both to choose from.
    final ayyub = voices.firstWhere((v) => v.name == 'محمد أيوب');
    expect(ayyub.variants.length, 2);
    expect(voices.where((v) => v.name == 'محمد أيوب').length, 1);
  });

  test('a name the catalogue spells differently still finds the man', () async {
    final q = await Qiraat.load();
    final hafs = q.riwayahs.firstWhere((r) => r.id == 'hafs_an_asim');
    final names = hafs.voices.map((v) => v.name).toList();
    expect(names, contains('عبد الله جابر'));
    expect(names, contains('بندر بليلة'));
    expect(names, isNot(contains('علي جابر')));
    expect(names, isNot(contains('بندر بليله')));
    // The spelling people type finds him too.
    expect(plainArabic('بندر بليله'), plainArabic('بندر بليلة'));
    expect(plainArabic('عبد الله جابر'), plainArabic('عبدالله جابر'));
  });

  test('his names lead every narration they recite, the rest wait behind', () async {
    final q = await Qiraat.load();
    for (final id in ['hafs_an_asim', 'warsh_an_nafi', 'qalun_an_nafi', 'duri_an_abu_amr']) {
      final r = q.riwayahs.firstWhere((x) => x.id == id);
      final lead = r.lead.map((v) => v.name).toList();
      expect(lead, contains('محمود خليل الحصري'), reason: id);
      expect(lead.length, lessThanOrEqualTo(13), reason: id);
      // Nobody appears twice, and nobody named is left in the rest.
      expect(r.rest.where((v) => isWanted(v.name)), isEmpty, reason: id);
      expect(r.lead.length + r.rest.length, r.voices.length, reason: id);
    }
    final hafs = q.riwayahs.firstWhere((x) => x.id == 'hafs_an_asim');
    final lead = hafs.lead.map((v) => v.name).toList();
    expect(lead, contains('عبدالباسط عبدالصمد'));
    expect(lead, contains('محمد صديق المنشاوي'));
    expect(lead, contains('بندر بليلة'));
  });

  test('every narration with audio opens on its own reciters', () async {
    final q = await Qiraat.load();
    for (final r in q.riwayahs.where((r) => !r.soon)) {
      expect(r.voices, isNotEmpty, reason: '${r.name} has no one to show');
      expect(r.whole, isNotEmpty, reason: '${r.name} leads with nobody');
    }
  });
}
