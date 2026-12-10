import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/prophets.dart';
import 'package:quran_rooms/stories.dart';

/// Ahmed opened «ذو الكفل» and found an empty list: the grid carried a name no
/// episode was filed under. This keeps the grid and the manifest telling the
/// same story — every tile opens something, and every episode is reachable.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await StoryFeed.load();
  });

  test('every prophet tile opens at least one episode', () {
    final episodes = StoryFeed.episodes.value;
    final empty = <String>[
      for (final p in kProphets)
        if (!episodes.any((e) => e.prophets.contains(p.name))) p.name,
    ];
    expect(empty, isEmpty, reason: 'tiles with no episodes: $empty');
  });

  test('every episode is reachable from a tile', () {
    final names = kProphets.map((p) => p.name).toSet();
    final orphans = <String>[
      for (final e in StoryFeed.episodes.value)
        if (!e.prophets.any(names.contains)) e.id,
    ];
    expect(orphans, isEmpty, reason: 'episodes no tile can reach: $orphans');
  });

  test('no two tiles carry the same name', () {
    final names = kProphets.map((p) => p.name).toList();
    expect(names.toSet().length, names.length);
  });
}
