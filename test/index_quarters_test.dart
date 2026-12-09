import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/mushaf_pages.dart';
import 'package:quran_rooms/mushaf_quarters.dart';

/// A quarter's page span ends where the quarter ends, not where the next one
/// opens: a quarter that opens at the top of a page leaves that page to the
/// quarter before it.
void main() {
  test('every quarter ends before the next one opens', () {
    for (var i = 0; i < 240; i++) {
      final start = kQuarterStart[i * 3 + 2];
      final last = kQuarterLastPage[i];
      expect(last, greaterThanOrEqualTo(start), reason: 'quarter ${i + 1}');
      if (i + 1 < 240) {
        final next = kQuarterStart[(i + 1) * 3 + 2];
        expect(last, lessThanOrEqualTo(next), reason: 'quarter ${i + 1}');
      }
    }
  });

  test('a quarter that opens at the top of a page ends on the page before', () {
    // Al-Baqarah 92 opens page 17; the quarter before it ends on 16.
    expect(kQuarterLastPage[5], 16);
    expect(kQuarterStart[6 * 3 + 2], 17);
    // The last quarter runs to the end of the mushaf.
    expect(kQuarterLastPage[239], kPageCount);
  });
}
