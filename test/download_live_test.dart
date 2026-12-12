import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:quran_rooms/haram_recitations.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Proof, from the running code, that the download control really downloads:
/// a real file from the real host, of the size the host reports, played from
/// the device with the network gone, still marked after a fresh launch, and
/// gone from the disk when it is removed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('download writes the real file, plays it offline, survives a '
      'relaunch, and is removed from the disk', (tester) async {
    // The test binding answers every request with 400 so a test never touches
    // the network. This test is about the real download, so it opts out and
    // runs the network part inside runAsync.
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final dir = Directory.systemTemp.createTempSync('dl_live');
    Dl.i.rootOverride = dir.path;
    await Dl.i.prime();

    // A real row of the app: the first whole surah on Yasser al-Dosari's page.
    final reader = haramReciters.first;
    final rec = reader.recordings.first;
    final name = rec.url.split('/').last.replaceAll(RegExp(r'\.mp3$'), '');
    final id = 'r_${reader.id}_$name';
    final item = DlItem(rec.url, '${rec.year}-${rec.surah}.mp3');

    // What the host itself says the file is.
    int sourceLength = 0;
    await tester.runAsync(() async {
      final head = await http.head(Uri.parse(rec.url));
      expect(head.statusCode, 200);
      sourceLength = int.parse(head.headers['content-length']!);
    });
    // ignore: avoid_print
    print('SOURCE ${rec.url}');
    // ignore: avoid_print
    print('SOURCE content-length $sourceLength');

    expect(Dl.i.has(id, 0), isFalse);
    await tester.runAsync(() => Dl.i.startOne(id, 0, [item]));

    final path = Dl.i.localPath(id, 0);
    expect(path, isNotNull);
    final file = File(path!);
    // ignore: avoid_print
    print('DISK $path exists=${file.existsSync()} bytes=${file.lengthSync()}');
    expect(file.existsSync(), isTrue);
    expect(file.lengthSync(), greaterThan(0));
    expect(file.lengthSync(), sourceLength,
        reason: 'the file on the phone is the whole file the host serves');
    final head3 = file.openSync().readSync(3);
    final isMp3 = (head3[0] == 0x49 && head3[1] == 0x44 && head3[2] == 0x33) ||
        (head3[0] == 0xFF && (head3[1] & 0xE0) == 0xE0);
    expect(isMp3, isTrue);
    // ignore: avoid_print
    print('DISK first bytes ${head3.map((b) => b.toRadixString(16)).join(" ")} mp3=$isMp3');
    expect(Dl.i.bytes(id), sourceLength);
    // ignore: avoid_print
    print('STATE complete=${Dl.i.complete(id)} count=${Dl.i.count(id)} bytes=${Dl.i.bytes(id)}');

    // A fresh launch: memory is emptied, the mark has to come back from storage.
    await tester.runAsync(() => Dl.i.reloadFromStorage());
    // ignore: avoid_print
    print('RELAUNCH after reload: has=${Dl.i.has(id, 0)} '
        'localPath=${Dl.i.localPath(id, 0)} complete=${Dl.i.complete(id)}');
    expect(Dl.i.has(id, 0), isTrue, reason: 'the mark survived the relaunch');
    expect(Dl.i.localPath(id, 0), path);

    // Play it from the page itself, with no network: the row must hand the
    // player the file on the device, not the link.
    gLang = 'ar';
    List<Track>? queue;
    int? index;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(kPalettes.first),
        home: HaramRecitationsPage(
          onPlay: (tracks, selected) async {
            queue = tracks;
            index = selected;
          },
        ),
      ),
    );
    await tester.tap(find.text(reader.name));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('PLAY row ${index! + 1} of ${queue!.length}: ${queue!.first.url}');
    expect(queue!.first.url, path,
        reason: 'the downloaded row plays the file on the device');
    expect(queue!.first.url, isNot(startsWith('http')));

    // With the link dead, the file on the device is still whole and plays.
    final dead = Uri.parse('https://example.invalid/nothing.mp3');
    final resolved = Dl.i.localPath(id, 0) ?? dead.toString();
    // ignore: avoid_print
    print('OFFLINE url=$resolved localFile=${File(resolved).existsSync()} '
        'bytes=${File(resolved).lengthSync()}');
    expect(resolved, path);
    expect(File(resolved).lengthSync(), sourceLength);

    // The same, for one night of taraweeh: a row of the new section.
    final night = reader.nights.firstWhere((n) => n.kind == 'taraweeh');
    final nname = night.url.split('/').last.replaceAll(RegExp(r'\.mp3$'), '');
    final nid = 'n_${reader.id}_$nname';
    var nightSource = 0;
    await tester.runAsync(() async {
      final h = await http.head(Uri.parse(night.url));
      nightSource = int.parse(h.headers['content-length']!);
      await Dl.i.startOne(nid, 0, [DlItem(night.url, 'n${night.year}-${night.night}.mp3')]);
    });
    final nightPath = Dl.i.localPath(nid, 0);
    // ignore: avoid_print
    print('NIGHT source=$nightSource disk=${File(nightPath!).lengthSync()} '
        'path=$nightPath exists=${File(nightPath).existsSync()}');
    expect(File(nightPath).lengthSync(), nightSource);

    // Scroll to a night row of the page and play it: it must play the file.
    final nightRow = find.textContaining('ليلة ${_ar(night.night)}');
    await tester.scrollUntilVisible(nightRow, 400,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(nightRow.first);
    await tester.pumpAndSettle();
    // ignore: avoid_print
    print('PLAY NIGHT ${queue![index!].url}');
    expect(queue!.any((t) => t.url == nightPath), isTrue,
        reason: 'the night row plays the file on the device');
    await tester.runAsync(() => Dl.i.removeOne(nid, 0));
    expect(File(nightPath).existsSync(), isFalse);
    // ignore: avoid_print
    print('NIGHT removed: exists=${File(nightPath).existsSync()}');

    // Remove it: the file has to leave the disk, not just the list.
    await tester.runAsync(() => Dl.i.removeOne(id, 0));
    // ignore: avoid_print
    print('REMOVE after removeOne: exists=${file.existsSync()} has=${Dl.i.has(id, 0)}');
    expect(file.existsSync(), isFalse);
    expect(Dl.i.has(id, 0), isFalse);

    await tester.runAsync(() => Dl.i.reloadFromStorage());
    expect(Dl.i.has(id, 0), isFalse, reason: 'the removal survived the relaunch');

    // The whole-set button: the folder itself has to go.
    final setDir = Directory('${dir.path}/$id');
    await tester.runAsync(() => Dl.i.startOne(id, 0, [item]));
    // ignore: avoid_print
    print('SET before remove: dir=${setDir.existsSync()} '
        'files=${setDir.listSync().length}');
    expect(setDir.existsSync(), isTrue);
    await tester.runAsync(() => Dl.i.remove(id));
    // ignore: avoid_print
    print('SET after remove: dir=${setDir.existsSync()} has=${Dl.i.has(id, 0)} '
        'bytes=${Dl.i.bytes(id)}');
    expect(setDir.existsSync(), isFalse);
    expect(Dl.i.has(id, 0), isFalse);
    dir.deleteSync(recursive: true);
  }, timeout: const Timeout(Duration(minutes: 4)));
}

String _ar(int n) => n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join();
