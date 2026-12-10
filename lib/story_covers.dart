import 'prophets.dart' show prophetImage;
import 'stories.dart';

/// The cover each episode carries, chosen by what the episode is about rather
/// than by its place in the list.
///
/// The plan's own pictures are used exactly where it drew them: the hijra for
/// الحلقة ١٠, the mosque for الحلقة ١١, and from الحلقة ٣٦ on each stretch has
/// its own. Everything before that is set by subject here.
const Map<String, String> _kCover = <String, String>{
  'seerah-26': 'c01-makkah', // جزيرة العرب قبل البعثة: the town and the Kaaba before the call
  // c-ep02-fil and c-ep03-mawlid have not arrived yet; these two stand in
  // until they do, and nothing else changes when they are swapped in.
  'seerah-27': 'c12-fath', // عام الفيل
  'seerah-28': 'c15-qibla', // المولد والنشأة
  'seerah-29': 'c-ep04-shabab', // شبابه قبل الزواج: the Kaaba being rebuilt
  'seerah-30': 'c02-hira', // بدء الوحي: the path up to the cave of Hira
  'seerah-31': 'c04-dawa', // الصدع والمواجهة: the house where the first Muslims met
  'seerah-32-33': 'c-ep07-muqataa', // المقاطعة والحبشة وإسلام عمر: the parchment on the wall
  'seerah-34': 'c-ep08-huzn', // عام الحزن والطائف: the road out toward Ta'if
  'seerah-35': 'c-ep09-aqaba', // العقبة والهجرة: the pass at night
  'seerah-36': 'c05-hijra', // الهجرة: the caravan on the road (the plan's own picture)
  'seerah-37': 'c07-masjid', // أبو أيوب والمسجد: the first courtyard mosque
  'seerah-38': 'c13-suffa', // أهل الصفة
  'seerah-39': 'c14-adhan', // الأذان
  'seerah-40': 'c15-qibla', // القبلة
  'seerah-41': 'c08-badr', // أول راية
};

/// The stretches the plan drew a picture for, from الحلقة ٣٦ on, by the
/// episode's number in the plan.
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
String storyCover(Story s) {
  final named = _kCover[s.id];
  if (named != null) return 'assets/stories/covers/$named.jpg';
  final n = planNumber(s);
  if (n != null) {
    for (final r in _kPlanned) {
      if (n >= (r[0] as int) && n <= (r[1] as int)) {
        return 'assets/stories/covers/${r[2]}.jpg';
      }
    }
  }
  final who = s.prophets.isEmpty ? null : s.prophets.first;
  return who == null ? 'assets/stories/covers/c01-makkah.jpg' : prophetImage(who);
}
