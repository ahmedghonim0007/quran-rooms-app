import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show AssetManifest, rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'i18n.dart';
import 'main.dart' show audio, Backdrop;
import 'prayer.dart';
import 'theme.dart';

/// One dhikr: the text as it is recited, how many times the counter wants it,
/// and the audio asset that recites it.
class AdhkarEntry {
  const AdhkarEntry({required this.id, required this.audio, required this.text, required this.repeat, this.note});
  final String id;
  final String audio;
  final String text;
  final int repeat;

  /// Counts that belong to a part of the dhikr rather than to the whole of it.
  final String? note;

  factory AdhkarEntry.fromJson(Map<String, dynamic> j) => AdhkarEntry(
        id: '${j['id']}',
        audio: '${j['audio'] ?? ''}',
        text: '${j['text'] ?? ''}',
        repeat: (j['repeat'] as num?)?.toInt() ?? 1,
        note: j['note'] as String?,
      );
}

class AdhkarSection {
  const AdhkarSection({required this.id, required this.title, required this.entries});
  final String id;
  final String title;
  final List<AdhkarEntry> entries;
}

class AdhkarList {
  const AdhkarList({required this.id, required this.title, required this.entries});
  final String id;
  final String title;
  final List<AdhkarEntry> entries;
}

class AdhkarData {
  const AdhkarData({required this.lists, required this.hisn});
  final List<AdhkarList> lists;
  final List<AdhkarSection> hisn;

  AdhkarList? byId(String id) {
    for (final l in lists) {
      if (l.id == id) return l;
    }
    return null;
  }

  static AdhkarData? _cached;

  static Future<AdhkarData> load() async {
    final c = _cached;
    if (c != null) return c;
    final raw = await rootBundle.loadString('assets/adhkar/adhkar.json');
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final lists = <AdhkarList>[];
    for (final l in (m['lists'] as List)) {
      final lm = l as Map<String, dynamic>;
      if (lm['id'] == 'hisn') continue;
      lists.add(AdhkarList(
        id: '${lm['id']}',
        title: '${lm['title']}',
        entries: (lm['entries'] as List)
            .map((e) => AdhkarEntry.fromJson(e as Map<String, dynamic>))
            .toList(growable: false),
      ));
    }
    final hisn = <AdhkarSection>[];
    for (final l in (m['lists'] as List)) {
      final lm = l as Map<String, dynamic>;
      if (lm['id'] != 'hisn') continue;
      for (final s in (lm['sections'] as List)) {
        final sm = s as Map<String, dynamic>;
        hisn.add(AdhkarSection(
          id: '${sm['id']}',
          title: '${sm['title']}',
          entries: (sm['entries'] as List)
              .map((e) => AdhkarEntry.fromJson(e as Map<String, dynamic>))
              .toList(growable: false),
        ));
      }
    }
    return _cached = AdhkarData(lists: lists, hisn: hisn);
  }
}

/// When the current round of a list started: fajr for the morning, asr for the
/// evening, from the place the user saved. Without a place, the day itself.
Future<DateTime> adhkarRoundStart(String listId) async {
  final now = DateTime.now();
  final midnight = DateTime(now.year, now.month, now.day);
  try {
    final s = await PrayerSettings.load();
    final place = s.place;
    if (place == null) return midnight;
    final method = s.effectiveMethod();
    PrayerDay day = computeDay(place, now, method, hanafi: s.hanafi);
    DateTime start = listId == 'evening' ? day.asr : day.fajr;
    if (now.isBefore(start)) {
      day = computeDay(place, now.subtract(const Duration(days: 1)), method, hanafi: s.hanafi);
      start = listId == 'evening' ? day.asr : day.fajr;
    }
    return start;
  } catch (_) {
    return midnight;
  }
}

String _dayStamp(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The tapped counts of one list, kept per round so the bar starts empty again
/// at the next fajr or asr.
class AdhkarProgress {
  AdhkarProgress(this.stamp, this.counts);
  final String stamp;
  final Map<String, int> counts;

  static String _key(String listId) => 'adhkar_v1_$listId';

  static Future<AdhkarProgress> load(String listId) async {
    final stamp = _dayStamp(await adhkarRoundStart(listId));
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key(listId));
    if (raw != null) {
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        if (m['stamp'] == stamp) {
          final c = <String, int>{};
          (m['counts'] as Map<String, dynamic>).forEach((k, v) => c[k] = (v as num).toInt());
          return AdhkarProgress(stamp, c);
        }
      } catch (_) {}
    }
    return AdhkarProgress(stamp, <String, int>{});
  }

  Future<void> save(String listId) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key(listId), jsonEncode({'stamp': stamp, 'counts': counts}));
  }

  int done(AdhkarList list) {
    var n = 0;
    for (final e in list.entries) {
      if ((counts[e.id] ?? 0) >= e.repeat) n++;
    }
    return n;
  }

  double ratio(AdhkarList list) => list.entries.isEmpty ? 0 : done(list) / list.entries.length;
}

/// The hub the home tile opens: the two timed lists and the rest of Hisn.
class AdhkarPage extends StatefulWidget {
  const AdhkarPage({super.key});
  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

class _AdhkarPageState extends State<AdhkarPage> {
  AdhkarData? _data;
  final Map<String, AdhkarProgress> _prog = {};

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final d = await AdhkarData.load();
    final p = <String, AdhkarProgress>{};
    for (final l in d.lists) {
      p[l.id] = await AdhkarProgress.load(l.id);
    }
    if (!mounted) return;
    setState(() {
      _data = d;
      _prog
        ..clear()
        ..addAll(p);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final d = _data;
    return Backdrop(child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: p.text,
        elevation: 0,
        title: Text(t('قائمة الأذكار'), style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
      ),
      body: d == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                for (final l in d.lists) ...[
                  _card(
                    p,
                    title: t(l.title),
                    sub: t('{done} من {all}').replaceAll('{done}', '${_prog[l.id]?.done(l) ?? 0}').replaceAll('{all}', '${l.entries.length}'),
                    ratio: _prog[l.id]?.ratio(l) ?? 0,
                    onTap: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => AdhkarListPage(listId: l.id)),
                      );
                      _boot();
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                _card(
                  p,
                  title: t('حصن المسلم'),
                  sub: t('{n} ذكرًا').replaceAll('{n}', '${d.hisn.fold<int>(0, (a, s) => a + s.entries.length)}'),
                  ratio: null,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AdhkarHisnPage(sections: d.hisn)),
                  ),
                ),
              ],
            ),
    ));
  }

  Widget _card(Pal p, {required String title, required String sub, required double? ratio, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: p.raised,
          border: Border.all(color: p.line(.09)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(color: p.text, fontSize: 17, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(sub, style: TextStyle(color: p.dim, fontSize: 13)),
                ]),
              ),
              Icon(Icons.chevron_left_rounded, color: p.dim, size: 22),
            ]),
            if (ratio != null) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 5,
                  backgroundColor: p.line(.09),
                  valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One timed list: the bar on top, then each dhikr with its counter.
class AdhkarListPage extends StatefulWidget {
  const AdhkarListPage({super.key, required this.listId});
  final String listId;
  @override
  State<AdhkarListPage> createState() => _AdhkarListPageState();
}

class _AdhkarListPageState extends State<AdhkarListPage> {
  AdhkarList? _list;
  AdhkarProgress? _prog;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final d = await AdhkarData.load();
    final l = d.byId(widget.listId);
    final pr = await AdhkarProgress.load(widget.listId);
    if (!mounted) return;
    setState(() {
      _list = l;
      _prog = pr;
    });
  }

  /// Plays the whole list in order, or starts it again from the top.
  Future<void> _play(AdhkarList l, bool restart) async {
    final q = <Track>[];
    for (var i = 0; i < l.entries.length; i++) {
      final e = l.entries[i];
      if (e.audio.isEmpty) continue;
      q.add(Track('asset:assets/adhkar/${e.audio}', t(l.title), '${i + 1}/${l.entries.length}'));
    }
    if (q.isEmpty) return;
    if (restart) {
      await audio.playQueue(q, 0);
    } else if (audio.track?.url.startsWith('asset:assets/adhkar/') == true) {
      await audio.play();
    } else {
      await audio.playQueue(q, 0);
    }
  }

  Widget _round(Pal p, IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
          child: Icon(icon, color: p.onAccent, size: 22),
        ),
      );

  void _tap(AdhkarEntry e) {
    final pr = _prog;
    if (pr == null) return;
    final n = (pr.counts[e.id] ?? 0) + 1;
    setState(() => pr.counts[e.id] = n <= e.repeat ? n : e.repeat);
    pr.save(widget.listId);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final l = _list;
    final pr = _prog;
    return Backdrop(child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: p.text,
        elevation: 0,
        title: Text(l == null ? '' : t(l.title), style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
      ),
      body: l == null || pr == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: pr.ratio(l),
                          minHeight: 6,
                          backgroundColor: p.line(.09),
                          valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(children: [
                        _round(p, Icons.play_arrow_rounded, () => _play(l, false)),
                        const SizedBox(width: 8),
                        _round(p, Icons.replay_rounded, () => _play(l, true)),
                        const SizedBox(width: 10),
                        Text(
                          t('{done} من {all}').replaceAll('{done}', '${pr.done(l)}').replaceAll('{all}', '${l.entries.length}'),
                          style: TextStyle(color: p.dim, fontSize: 12.5),
                        ),
                        const Spacer(),
                        if (pr.done(l) == l.entries.length)
                          Row(children: [
                            Icon(Icons.check_circle_rounded, size: 16, color: p.accent),
                            const SizedBox(width: 6),
                            Text(t('خلصت'), style: TextStyle(color: p.accent, fontSize: 12.5)),
                          ]),
                      ]),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: l.entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final e = l.entries[i];
                      final n = pr.counts[e.id] ?? 0;
                      final done = n >= e.repeat;
                      return _row(p, e, n, done);
                    },
                  ),
                ),
              ],
            ),
    ));
  }

  Widget _row(Pal p, AdhkarEntry e, int n, bool done) {
    return InkWell(
      onTap: () => _tap(e),
      onLongPress: () {
        final pr = _prog;
        if (pr == null) return;
        setState(() => pr.counts.remove(e.id));
        pr.save(widget.listId);
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: done ? Color.alphaBlend(p.tint(.10), p.raised) : p.raised,
          border: Border.all(color: done ? p.tint(.35) : p.line(.09)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              e.text,
              textAlign: TextAlign.right,
              textDirection: TextDirection.rtl,
              style: TextStyle(color: p.text, fontSize: 17, height: 1.9),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: done ? p.accent : p.line(.07),
                ),
                child: Text(
                  e.repeat > 1 ? '$n / ${e.repeat}' : '$n / 1',
                  style: TextStyle(color: done ? p.onAccent : p.dim, fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              if (done) Icon(Icons.check_rounded, size: 18, color: p.accent),
              const Spacer(),
              Text(t('اضغط للعد'), style: TextStyle(color: p.dim, fontSize: 11.5)),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Hisn al-Muslim, section by section. A dhikr gets its play button as soon as
/// its recording is in the bundle.
class AdhkarHisnPage extends StatefulWidget {
  const AdhkarHisnPage({super.key, required this.sections});
  final List<AdhkarSection> sections;
  @override
  State<AdhkarHisnPage> createState() => _AdhkarHisnPageState();
}

class _AdhkarHisnPageState extends State<AdhkarHisnPage> {
  Set<String> _bundled = const <String>{};

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    var keys = const <String>{};
    try {
      final m = await AssetManifest.loadFromAssetBundle(rootBundle);
      keys = m.listAssets().toSet();
    } catch (_) {}
    if (mounted) setState(() => _bundled = keys);
  }

  void _play(AdhkarSection s, AdhkarEntry e) {
    if (e.audio.isEmpty) return;
    audio.playOne(Track('asset:assets/adhkar/${e.audio}', s.title, '${e.repeat}x'));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final sections = widget.sections;
    return Backdrop(child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: p.text,
        elevation: 0,
        title: Text(t('حصن المسلم'), style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: sections.length,
        itemBuilder: (_, i) {
          final s = sections[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: p.raised,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: p.line(.09)),
              ),
              child: Theme(
                data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                child: ExpansionTile(
                  tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  iconColor: p.dim,
                  collapsedIconColor: p.dim,
                  title: Text('${s.title}', style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w600)),
                  subtitle: Text('${s.entries.length}', style: TextStyle(color: p.dim, fontSize: 12)),
                  children: [
                    for (final e in s.entries)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              e.text,
                              textAlign: TextAlign.right,
                              textDirection: TextDirection.rtl,
                              style: TextStyle(color: p.text, fontSize: 16, height: 1.9),
                            ),
                            Row(children: [
                              if (e.repeat > 1)
                                Text('${e.repeat}x', style: TextStyle(color: p.dim, fontSize: 12)),
                              if ((e.note ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: Text('${e.note}', style: TextStyle(color: p.dim, fontSize: 11.5)),
                                ),
                              const Spacer(),
                              if (_bundled.contains('assets/adhkar/${e.audio}'))
                                InkWell(
                                  onTap: () => _play(s, e),
                                  customBorder: const CircleBorder(),
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: p.line(.07)),
                                    child: Icon(Icons.play_arrow_rounded, size: 18, color: p.accent),
                                  ),
                                ),
                            ]),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    ));
  }
}
