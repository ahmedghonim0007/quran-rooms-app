import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'adhkar_voice.dart';
import 'ui_sound.dart';
import 'data.dart';
import 'i18n.dart';
import 'main.dart' show audio, Backdrop;
import 'prayer.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// One dhikr: the text as it is recited, how many times the counter wants it,
/// and the audio asset that recites it.
class AdhkarEntry {
  const AdhkarEntry({required this.id, required this.audio, required this.text, required this.repeat, this.note, this.virtue, this.source});
  final String id;
  final String audio;
  final String text;
  final int repeat;

  /// Counts that belong to a part of the dhikr rather than to the whole of it.
  final String? note;

  /// The reward the book records for this dhikr. Empty for most of them, and
  /// the line is simply not drawn then.
  final String? virtue;

  /// Where the text is taken from, when the book states it. Mostly empty.
  final String? source;

  factory AdhkarEntry.fromJson(Map<String, dynamic> j) => AdhkarEntry(
        id: '${j['id']}',
        audio: '${j['audio'] ?? ''}',
        text: '${j['text'] ?? ''}',
        repeat: (j['repeat'] as num?)?.toInt() ?? 1,
        note: j['note'] as String?,
        virtue: j['virtue'] as String?,
        // The old lists carry the source as a small map; only a plain string is
        // shown on the card.
        source: j['source'] is String ? j['source'] as String : null,
      );
}

class AdhkarSection {
  const AdhkarSection({required this.id, required this.title, required this.entries, this.plain});
  final String id;
  final String title;

  /// The same title without its vowel marks, so a search typed plain still
  /// finds the chapter.
  final String? plain;
  final List<AdhkarEntry> entries;

  bool matches(String q) {
    final needle = q.trim();
    if (needle.isEmpty) return true;
    if (title.contains(needle)) return true;
    return (plain ?? '').contains(needle);
  }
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
    // A chapter of Hisn al-Muslim opens the same list page as the two timed
    // lists, so it is handed over in the same shape.
    for (final s in hisn) {
      if (s.id == id) return AdhkarList(id: s.id, title: s.title, entries: s.entries);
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
    // حصن المسلم: كل أبواب الكتاب، من ملفه هو.
    final hisn = <AdhkarSection>[];
    try {
      final hraw = await rootBundle.loadString('assets/adhkar/hisn.json');
      final hm = jsonDecode(hraw) as Map<String, dynamic>;
      for (final c in (hm['chapters'] as List)) {
        final cm = c as Map<String, dynamic>;
        hisn.add(AdhkarSection(
          id: '${cm['id']}',
          title: '${cm['title']}',
          plain: cm['title_plain'] as String?,
          entries: (cm['entries'] as List)
              .map((e) => AdhkarEntry.fromJson(e as Map<String, dynamic>))
              .toList(growable: false),
        ));
      }
    } catch (_) {}
    if (hisn.isEmpty) {
      // A build without the file falls back to whatever the old list carried.
      for (final l in (m['lists'] as List)) {
        final lm = l as Map<String, dynamic>;
        if (lm['id'] != 'hisn') continue;
        for (final sec in (lm['sections'] as List)) {
          final sm = sec as Map<String, dynamic>;
          hisn.add(AdhkarSection(
            id: '${sm['id']}',
            title: '${sm['title']}',
            entries: (sm['entries'] as List)
                .map((e) => AdhkarEntry.fromJson(e as Map<String, dynamic>))
                .toList(growable: false),
          ));
        }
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

/// The tapped count, written so the numbers keep their order inside a
/// right-to-left line: done first, then the total. Without this the two numbers
/// swap places and the line reads "3 من 0" for one dhikr of three.
Widget _count(Pal p, int done, int all) {
  final st = TextStyle(color: p.dim, fontSize: 13);
  // The words come from the one translated template, but the pieces are laid
  // out left to right on purpose: done, then the word, then the total. Written
  // as a single right-to-left line the two numbers swap places, and one dhikr
  // of three reads "3 من 0".
  final tpl = t('{done} من {all}');
  final i = tpl.indexOf('{done}');
  final j = tpl.indexOf('{all}');
  final head = i > 0 ? tpl.substring(0, i) : '';
  final mid = i >= 0 && j > i ? tpl.substring(i + 6, j) : ' ';
  final tail = j >= 0 ? tpl.substring(j + 5) : '';
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      if (head.isNotEmpty) Text(head, style: st),
      Text('$done', style: st, textDirection: TextDirection.ltr),
      Text(mid, style: st),
      Text('$all', style: st, textDirection: TextDirection.ltr),
      if (tail.isNotEmpty) Text(tail, style: st),
    ]),
  );
}

/// The hub the home tile opens: the two timed lists, then a chapter of Hisn
/// al-Muslim for every subject, each opening a list of its own.
class AdhkarPage extends StatefulWidget {
  const AdhkarPage({super.key});
  @override
  State<AdhkarPage> createState() => _AdhkarPageState();
}

class _AdhkarPageState extends State<AdhkarPage> {
  AdhkarData? _data;
  final Map<String, AdhkarProgress> _prog = {};

  /// What he typed in the chapter search.
  String _q = '';

  List<AdhkarSection> get _shown =>
      (_data?.hisn ?? const <AdhkarSection>[]).where((s) => s.matches(_q)).toList(growable: false);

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
    for (final sec in d.hisn) {
      p[sec.id] = await AdhkarProgress.load(sec.id);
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
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: 1 + _shown.length,
              itemBuilder: (c, i) {
                if (i == 0) return _hubHead(p, d);
                final sec = _shown[i - 1];
                final list = AdhkarList(id: sec.id, title: sec.title, entries: sec.entries);
                final done = _prog[sec.id]?.done(list) ?? 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _chapterCard(p, sec, done, list),
                );
              },
            ),
    ));
  }

  /// The two timed lists, then the book's chapters with a search of their own.
  Widget _hubHead(Pal p, AdhkarData d) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final l in d.lists) ...[
        _card(
          p,
          title: t(l.title),
          sub: _count(p, _prog[l.id]?.done(l) ?? 0, l.entries.length),
          ratio: _prog[l.id]?.ratio(l) ?? 0,
          onTap: () async {
            await Navigator.push(context, MaterialPageRoute(builder: (_) => AdhkarListPage(listId: l.id)));
            _boot();
          },
        ),
        const SizedBox(height: 10),
      ],
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
        child: Row(children: [
          Text(t('حصن المسلم'), style: TextStyle(color: p.text, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(width: 8),
          Text('${arDigits(d.hisn.length)} ${t('باب')}', style: TextStyle(color: p.dim, fontSize: 11.5)),
        ]),
      ),
      TextField(
        onChanged: (v) => setState(() => _q = v.trim()),
        style: TextStyle(color: p.text, fontSize: 12.5),
        decoration: InputDecoration(
          hintText: t('دوّر على باب...'),
          hintStyle: TextStyle(color: p.dim),
          prefixIcon: Icon(Icons.search_rounded, color: p.icon, size: 18),
          filled: true,
          fillColor: p.line(.05),
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
        ),
      ),
      const SizedBox(height: 10),
    ]);
  }

  /// One chapter: its number, its title, and how far he got in it.
  Widget _chapterCard(Pal p, AdhkarSection sec, int done, AdhkarList list) {
    final ratio = list.entries.isEmpty ? 0.0 : done / list.entries.length;
    return InkWell(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => AdhkarListPage(listId: sec.id)));
        _boot();
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: p.raised,
          border: Border.all(color: p.line(.08)),
        ),
        child: Row(children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.line(.06)),
            child: Text(arDigits(_num(sec)), style: TextStyle(color: p.text2, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sec.title, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: p.text, fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w600)),
              const SizedBox(height: 5),
              Row(children: [
                _count(p, done, list.entries.length),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 3,
                      backgroundColor: p.line(.08),
                      valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                    ),
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_left_rounded, color: p.dim, size: 20),
        ]),
      ),
    );
  }

  /// The book's own chapter number, read from its id.
  int _num(AdhkarSection sec) => int.tryParse(sec.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  Widget _card(Pal p, {required String title, required Widget sub, required double? ratio, required VoidCallback onTap}) {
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
                  sub,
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

/// The sound started from this screen stays on this screen: the bar under the
/// list plays, pauses and stops it without opening the app's player or any other
/// screen. It is only there while an adhkar recording is the one playing.
class _AdhkarSoundBar extends StatelessWidget {
  const _AdhkarSoundBar();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return AnimatedBuilder(
      animation: audio,
      builder: (_, __) {
        final track = audio.track;
        if (track == null || !track.url.startsWith('asset:assets/adhkar/')) {
          return const SizedBox.shrink();
        }
        final total = audio.dur?.inMilliseconds ?? 0;
        final pos = audio.position.inMilliseconds.clamp(0, total == 0 ? 1 : total);
        return Container(
          margin: EdgeInsets.fromLTRB(16, 0, 16, 12 + MediaQuery.paddingOf(context).bottom),
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          decoration: BoxDecoration(
            color: p.raised,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.line(.12)),
          ),
          child: Row(children: [
            InkWell(
              onTap: () => audio.playing ? audio.pause() : audio.play(),
              customBorder: const CircleBorder(),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
                child: Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: p.onAccent, size: 21),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: p.text, fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : pos / total,
                    minHeight: 3,
                    backgroundColor: p.line(.10),
                    valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 6),
            InkWell(
              onTap: () => audio.stop(),
              customBorder: const CircleBorder(),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(Icons.close_rounded, size: 18, color: p.dim),
              ),
            ),
          ]),
        );
      },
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

  /// So the reset button can take him back to the first dhikr of the list.
  final ScrollController _scroll = ScrollController();

  /// The list as one recording, when the app ships one for it: the order, the
  /// timings and the texts that the voice actually says.
  AdhkarVoice? _voice;
  AdhkarProgress? _prog;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final d = await AdhkarData.load();
    final l = d.byId(widget.listId);
    final pr = await AdhkarProgress.load(widget.listId);
    final voice = await AdhkarVoice.load(widget.listId);
    if (!mounted) return;
    // The screen opens silent: whatever was playing from the adhkar before it
    // stops here, and nothing is heard again until he presses play.
    final playing = audio.track;
    if (playing != null && playing.url.startsWith('asset:assets/adhkar/')) {
      audio.stop();
    }
    setState(() {
      _list = l;
      _prog = pr;
      _voice = voice;
    });
  }

  /// The list as the recording has it, offered above the list it covers: one
  /// door, and the screen behind it follows the voice.
  Widget _voiceCard(Pal p, AdhkarVoice v) {
    return InkWell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AdhkarVoicePage(voice: v, title: _list?.title ?? ''),
        ),
      ),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: Color.alphaBlend(p.tint(.07), p.raised),
          border: Border.all(color: p.tint(.30)),
        ),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
            child: Icon(Icons.play_arrow_rounded, color: p.onAccent, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${t('تسجيل كامل بصوت')} ${v.voice}',
                  style: TextStyle(color: p.text, fontSize: 13.5, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(t('النصوص والعدادات تفضل زي ما هي'),
                  style: TextStyle(color: p.dim, fontSize: 11, height: 1.4)),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Puts the whole list back to zero and takes him to the first dhikr. It
  /// touches the counters and nothing else: no setting, no audio, no saved
  /// place of any other list.
  Future<void> _resetAll(AdhkarList l) async {
    final pr = _prog;
    if (pr == null) return;
    setState(() => pr.counts.clear());
    await pr.save(widget.listId);
    if (_scroll.hasClients) {
      await _scroll.animateTo(0, duration: const Duration(milliseconds: 260), curve: Curves.easeOut);
    }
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
    final l = _list;
    if (pr == null || l == null) return;
    final wasDone = pr.done(l);
    final was = pr.counts[e.id] ?? 0;
    final n = was + 1;
    setState(() => pr.counts[e.id] = n <= e.repeat ? n : e.repeat);
    pr.save(widget.listId);
    if ((pr.counts[e.id] ?? 0) <= was) return;
    // The last dhikr of the list closing gets its own sound, not a tick.
    if (pr.done(l) == l.entries.length && wasDone < l.entries.length) {
      UiSound.i.complete();
    } else {
      UiSound.i.tick();
    }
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
                      if (_voice != null) _voiceCard(p, _voice!),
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
                        // Morning and evening carry the counter and the reset
                        // alone: the voice there is the whole recording, so a
                        // small play beside the reset is one button too many.
                        if (l.id != 'morning' && l.id != 'evening') ...[
                          _round(p, Icons.play_arrow_rounded, () => _play(l, false)),
                          const SizedBox(width: 8),
                        ],
                        _round(p, Icons.replay_rounded, () => _resetAll(l)),
                        const SizedBox(width: 10),
                        _count(p, pr.done(l), l.entries.length),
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
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    itemCount: l.entries.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final e = l.entries[i];
                      final n = pr.counts[e.id] ?? 0;
                      final done = n >= e.repeat;
                      return _row(p, l, e, n, done);
                    },
                  ),
                ),
              ],
            ),
      // The sound bar sits under the list and never scrolls with it.
      bottomNavigationBar: const _AdhkarSoundBar(),
    ));
  }

  /// سطر صغير تحت الذكر: عنوانه وبعده النص، بلون أهدى من نص الذكر.
  Widget _smallBlock(Pal p, String title, String body) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: p.line(.04),
            border: Border.all(color: p.line(.07)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: TextStyle(color: p.tint(.9), fontSize: 11, fontWeight: FontWeight.w800)),
            const SizedBox(height: 3),
            Text(body, textAlign: TextAlign.right, textDirection: TextDirection.rtl,
                style: TextStyle(color: p.text2, fontSize: 11.5, height: 1.75)),
          ]),
        ),
      );

  Widget _row(Pal p, AdhkarList list, AdhkarEntry e, int n, bool done) {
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
            if ((e.note ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(e.note!, textAlign: TextAlign.right, style: TextStyle(color: p.dim, fontSize: 11.5)),
              ),
            // الفضل والتخريج: بيتعرضوا بس لما الكتاب يذكرهم. مفيش سطر فاضي
            // ولا «غير متوفر»، والقسم ما بيبانش ناقص من غيرهم.
            if ((e.virtue ?? '').isNotEmpty) _smallBlock(p, t('الفضل'), e.virtue!),
            if ((e.source ?? '').isNotEmpty) _smallBlock(p, t('التخريج'), e.source!),
            const SizedBox(height: 10),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: done ? p.accent : p.line(.07),
                ),
                child: Text(
                  '$n/${e.repeat}',
                  textDirection: TextDirection.ltr,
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
