import 'prophets.dart' show prophetImage;
import 'stories.dart';

/// The fifteen pictures the plan drew for the seerah, in the order the art was
/// made.
const List<String> _kPool = <String>[
  'c01-makkah', 'c02-hira', 'c03-wahy', 'c04-dawa', 'c05-hijra',
  'c06-thawr', 'c07-masjid', 'c08-badr', 'c09-uhud', 'c10-khandaq',
  'c11-hudaybiya', 'c12-fath', 'c13-suffa', 'c14-adhan', 'c15-qibla',
];

/// The episodes the plan drew a picture for, by the episode's number in the
/// plan: from الحلقة ٣٦ on, each stretch of the seerah has its own picture.
const List<List<Object>> _kPlanned = <List<Object>>[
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
];

/// The episode's number in the plan, read from its id: seerah-36 is the plan's
/// thirty-sixth.
int? planNumber(Story s) {
  final i = s.id.lastIndexOf('-');
  if (i < 0) return null;
  return int.tryParse(s.id.substring(i + 1));
}

/// The cover for an episode.
///
/// The plan's own pictures are used exactly where it drew them. Before that
/// point the plan only suggested one picture for a stretch of six or eight
/// episodes, which put the same picture on every row of the list; there each
/// episode takes the next picture in turn instead, so no two rows side by side
/// carry the same one.
String storyCover(Story s) {
  final n = planNumber(s);
  if (n != null) {
    for (final r in _kPlanned) {
      if (n >= (r[0] as int) && n <= (r[1] as int)) {
        return 'assets/stories/covers/${r[2]}.jpg';
      }
    }
    if (n >= 26 && n < 36) {
      return 'assets/stories/covers/${_kPool[(4 + n - 26) % _kPool.length]}.jpg';
    }
  }
  final who = s.prophets.isEmpty ? null : s.prophets.first;
  return who == null ? 'assets/stories/covers/c01-makkah.jpg' : prophetImage(who);
}
