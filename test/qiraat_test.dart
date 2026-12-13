import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/qiraat.dart';

/// The catalogue rules that the screens depend on, and the redirect guard that
/// keeps a missing file from playing another reciter.
void main() {
  _voiceTests();
  _scheduleTests();
  _directTests();
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the catalogue loads all twenty narrations', () async {
    final q = await Qiraat.load();
    expect(q.riwayahs.length, 20);
    expect(q.reciterCount, 221);
  });

  test('every narration has someone to play', () async {
    final q = await Qiraat.load();
    // The four that had no audio at all were found on archive.org, so nothing
    // is left greyed out: every narration opens on real recitations.
    expect(q.riwayahs.where((r) => r.soon), isEmpty);
    for (final r in q.riwayahs) {
      expect(r.voices, isNotEmpty, reason: r.name);
    }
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
        // A community host is marked with its own rule instead of a folder.
        if (r.cdnDir.startsWith('@')) {
          expect(r.cdnDir.split(':').length, 2, reason: r.name);
          expect(r.base, contains(r.cdnDir.split(':').last), reason: r.name);
        } else {
          expect(r.cdnDir, endsWith('/'), reason: r.name);
        }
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
      expect(lead.length, lessThanOrEqualTo(14), reason: id);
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
      // Either one man has the whole narration, or the gap is filled by
      // someone else — but the surah list is never short.
      expect(r.schedule.length, 114, reason: r.name);
    }
  });
}

void _scheduleTests() {
  test('every narration now opens on all 114, and names who recites each', () async {
    final q = await Qiraat.load();
    expect(q.riwayahs.length, 20);
    for (final r in q.riwayahs) {
      final s = r.schedule;
      expect(s.length, 114, reason: '${r.name} covers ${s.length}');
      expect(s.keys.toSet(), Set<int>.from(List.generate(114, (i) => i + 1)), reason: r.name);
    }
  });

  test('the gap in هشام is filled by the man who has it, and credited to him', () async {
    final q = await Qiraat.load();
    final hisham = q.riwayahs.firstWhere((r) => r.id == 'hisham_an_ibn_amir');
    // ديبان has 27; surah 10 is not one of them, so it must come from السلطني.
    final ten = hisham.schedule[10]!;
    expect(ten.name, 'مفتاح السلطني');
    final one = hisham.schedule[1]!;
    expect(one.name, contains('ديبان'));
    // And his own 27 are still his.
    for (final s in [1, 2, 3, 85, 114]) {
      expect(hisham.schedule[s]!.name, isNot('مفتاح السلطني'), reason: '$s');
    }
  });

  test('archive.org files are the ones the host really holds', () async {
    final q = await Qiraat.load();
    final khallad = q.riwayahs.firstWhere((r) => r.id == 'khallad_an_hamzah');
    final man = khallad.reciters.single;
    expect(man.base, 'https://archive.org/download/khalladsaltani/');
    expect(man.urlFor(1), endsWith('001.mp3'));
    expect(man.urlFor(114), endsWith('114.mp3'));
    final wardan = q.riwayahs.firstWhere((r) => r.id == 'ibn_wardan_an_abu_jafar');
    final w = wardan.reciters.single;
    // The host names these files after the surah, so the name comes from its
    // own metadata, not from a guess.
    // The name is sent encoded: the host's own spelling, safe in a url.
    expect(w.urlFor(2), endsWith("002%20Al-Baqarah%20-%20Abu%20Ja'far%20-%20Ibn%20Wardan.mp3"));
  });

  test('a mirror hop is allowed only when it is the same file', () {
    final r = QiraatReciter(
      name: 'x', famous: false, complete: true,
      base: 'https://archive.org/download/khalladsaltani/',
      cdnDir: '@archive.org:khalladsaltani',
      surahs: [1],
    );
    const first = 'https://archive.org/download/khalladsaltani/001.mp3';
    expect(chainOk(r, [first, 'https://dn710007.ca.archive.org/0/items/khalladsaltani/001.mp3']), isTrue);
    // A different item, a different file, or a foreign host is refused.
    expect(chainOk(r, [first, 'https://dn710007.ca.archive.org/0/items/other/001.mp3']), isFalse);
    expect(chainOk(r, [first, 'https://dn710007.ca.archive.org/0/items/khalladsaltani/002.mp3']), isFalse);
    expect(chainOk(r, [first, 'https://evil.example/0/items/khalladsaltani/001.mp3']), isFalse);
  });
}

void _directTests() {
  test('a surah can be queued without resolving its redirect first', () async {
    final q = await Qiraat.load();
    final hafs = q.riwayahs.firstWhere((r) => r.id == 'hafs_an_asim');
    final ajmi = hafs.reciters.firstWhere((r) => r.name.contains('العجمي'));
    // The folder measured for him, and the surah file inside it.
    expect(ajmi.directUrlFor(1), '${ajmi.cdnDir}001.mp3');
    expect(ajmi.directUrlFor(114), '${ajmi.cdnDir}114.mp3');
    // A community host has no such folder: its own address is the file.
    final khallad = q.riwayahs.firstWhere((r) => r.id == 'khallad_an_hamzah').reciters.single;
    expect(khallad.directUrlFor(2), '${khallad.base}002.mp3');
    // Every surah of every narration has one, and they are all distinct.
    for (final r in q.riwayahs) {
      final urls = <String>{};
      for (final e in r.schedule.entries) {
        final u = e.value.directUrlFor(e.key);
        expect(u, startsWith('https://'), reason: r.name);
        expect(urls.add(u), isTrue, reason: '${r.name} surah ${e.key} repeats a url');
      }
    }
  });
}
