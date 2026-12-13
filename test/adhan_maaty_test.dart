import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';

void main() {
  test('يوسف معاطي is in the muezzin catalogue with his own recording', () {
    final i = kMuezzinin.indexWhere((m) => m.name == 'يوسف معاطي');
    expect(i, isNot(-1), reason: 'the muezzin is listed');
    final m = kMuezzinin[i];
    expect(m.tracks.length, 1);
    expect(m.tracks.first.url, contains('adhan-youssef-maaty.mp3'));
    expect(m.tracks.first.sub, 'يوسف معاطي');
    // Appended, so every index already saved on a phone still points at the
    // same muezzin it did before.
    expect(i, kMuezzinin.length - 1);

    // النقشبندي carries his old recording and the new one beside it.
    final n = kMuezzinin.firstWhere((m) => m.name == 'سيد النقشبندي');
    expect(n.tracks.length, greaterThanOrEqualTo(2));
    expect(n.tracks.any((x) => x.url.contains('adhan-naqshabandi-2.mp3')), isTrue);
  });
}
