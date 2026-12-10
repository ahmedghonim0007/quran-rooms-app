import 'prophets.dart' show prophetImage;
import 'stories.dart';

/// The picture an episode carries, by the number the episode has in the seerah
/// plan rather than the number the list shows. The plan's own art covers the
/// episodes it was drawn for; an episode outside that table falls back to the
/// picture of the prophet it belongs to.
const List<List<Object>> _kCoverRanges = <List<Object>>[
  // The plan's real pictures first: these episodes are the ones they were
  // drawn for.
  [36, 36, 'c05-hijra'],
  [37, 37, 'c07-masjid'],
  [38, 38, 'c13-suffa'],
  [39, 39, 'c14-adhan'],
  [40, 40, 'c15-qibla'],
  [41, 44, 'c08-badr'],
  [45, 48, 'c09-uhud'],
  [49, 52, 'c10-khandaq'],
  [53, 56, 'c11-hudaybiya'],
  [57, 60, 'c12-fath'],
  // Then the stretches the plan suggested a picture for.
  [1, 6, 'c01-makkah'],
  [7, 10, 'c02-hira'],
  [11, 14, 'c03-wahy'],
  [15, 22, 'c04-dawa'],
  [23, 30, 'c05-hijra'],
  [31, 35, 'c06-thawr'],
];

/// The episode's number in the plan, read from its id: seerah-36 is the plan's
/// thirty-sixth.
int? planNumber(Story s) {
  final i = s.id.lastIndexOf('-');
  if (i < 0) return null;
  return int.tryParse(s.id.substring(i + 1));
}

/// The cover for an episode.
String storyCover(Story s) {
  final n = planNumber(s);
  if (n != null) {
    for (final r in _kCoverRanges) {
      if (n >= (r[0] as int) && n <= (r[1] as int)) {
        return 'assets/stories/covers/${r[2]}.jpg';
      }
    }
  }
  final who = s.prophets.isEmpty ? null : s.prophets.first;
  return who == null ? 'assets/stories/covers/c01-makkah.jpg' : prophetImage(who);
}
