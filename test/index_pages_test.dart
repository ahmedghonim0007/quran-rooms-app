import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/mushaf_pages.dart';
import 'package:quran_rooms/mushaf_view.dart';

/// Every surah's page span in the index has to cover the page its last ayah
/// sits on. The print often sets that ayah on the page the next surah opens.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a surah ends on the page its last ayah sits on', () async {
    await MushafLines.ensure();
    // The three that the old rule got wrong in plain sight.
    expect(MushafLines.lastPageOf(27), 385, reason: 'النمل ends where القصص opens');
    expect(MushafLines.lastPageOf(82), 587, reason: 'الانفطار opens and ends on 587');
    expect(MushafLines.lastPageOf(1), 1);
    expect(MushafLines.lastPageOf(114), kPageCount);
    for (var s = 1; s <= 114; s++) {
      final first = kSurahPage[s - 1];
      final last = MushafLines.lastPageOf(s);
      expect(last >= first, isTrue, reason: 'surah $s: $first..$last');
      expect(last <= kPageCount, isTrue, reason: 'surah $s ends past the book');
    }
  });
}
