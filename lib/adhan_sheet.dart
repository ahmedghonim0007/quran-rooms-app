import 'dart:async';
/// The sheet that opens when a prayer is tapped: whose adhan calls it, and how
/// long before the time he wants to be warned.
///
/// Everything here is per prayer. The list is the adhan catalogue the app
/// already carries, so the muadhin he hears at Fajr is the same one he can play
/// from the الأذان section, and the recording is kept on the phone once chosen.
import 'track_length.dart';
import 'package:flutter/material.dart';

import 'adhan_bar.dart';
import 'audio_cache.dart';
import 'adhan_plan.dart';
import 'data.dart';
import 'i18n.dart';
import 'main.dart' show normAr, searchHit, audio;
import 'prayer.dart';
import 'theme.dart';

/// Opens the sheet for one row of the prayer screen. Returns true when he
/// saved something.
Future<bool> showAdhanSheet(
  BuildContext context, {
  required Pal pal,
  required int prayer,
  required DateTime time,
  required AdhanPlan plan,
  bool withAudio = true,
  Future<void> Function()? onSaved,
}) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        AdhanSheet(prayer: prayer, time: time, plan: plan, pal: pal, withAudio: withAudio, onSaved: onSaved),
  );
  return ok == true;
}

class AdhanSheet extends StatefulWidget {
  const AdhanSheet({
    super.key,
    required this.prayer,
    required this.time,
    required this.plan,
    required this.pal,
    this.withAudio = true,
    this.onSaved,
  });

  /// The row of [kPrayerKeys] this sheet is for.
  final int prayer;
  final DateTime time;
  final AdhanPlan plan;
  final Pal pal;

  /// Sunrise carries a plain notification and no voice, so it gets no muadhin
  /// list and no minutes field.
  final bool withAudio;

  /// Saving is the screen's job: it fetches the recording, stores the choice and
  /// writes the alarms again. The sheet only waits for it.
  final Future<void> Function()? onSaved;

  @override
  State<AdhanSheet> createState() => _AdhanSheetState();
}

class _AdhanSheetState extends State<AdhanSheet> {
  /// The muezzin being rehearsed right now, read from the one rehearsal state
  /// the bar also draws, so the two never disagree about what is playing.
  int? get _previewing {
    final a = AdhanPreview.i;
    if (!a.active || a.url.isEmpty) return null;
    final i = kMuezzinin.indexWhere((m) => m.tracks.any((x) => x.url == a.url));
    return i < 0 ? null : i;
  }

  void _onPreview() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    AdhanPreview.i.addListener(_onPreview);
    // The muezzin he already chose is the one he is most likely to rehearse, so
    // his recording is copied while the sheet is still being read.
    final chosen = c.muezzin.tracks;
    if (chosen.isNotEmpty) AudioCache.prefetchList(chosen.skip(c.ti).map((t) => t.url), limit: 1);
  }

  late AdhanChoice c = (widget.plan.by[widget.prayer] ?? AdhanChoice()).copy();
  late final TextEditingController _lead =
      TextEditingController(text: c.lead == 0 ? '' : '${c.lead}');
  String q = '';
  bool busy = false;

  Pal get p => widget.pal;

  @override
  void dispose() {
    AdhanPreview.i.removeListener(_onPreview);
    _lead.dispose();
    super.dispose();
  }

  void _setLead(int n) {
    setState(() {
      c.lead = n.clamp(0, 180);
      _lead.text = c.lead == 0 ? '' : '${c.lead}';
    });
  }

  Future<void> _save() async {
    if (busy) return;
    setState(() => busy = true);
    widget.plan.by[widget.prayer] = c;
    try {
      await widget.onSaved?.call();
    } catch (_) {}
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final list = q.isEmpty
        ? kMuezzinin
        : kMuezzinin
            .where((m) => searchHit(q, <String?>[
                  m.name,
                  m.sub,
                  for (final x in m.tracks) x.title,
                  for (final x in m.tracks) x.alias,
                ]))
            .toList();
    // The catalogue is long, so it lives in its own window: the minutes field
    // below must stay reachable without scrolling past sixty names.
    final window = (MediaQuery.of(context).size.height * .30).clamp(200.0, 340.0);
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: p.line(.1)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox(height: 10),
        Container(width: 42, height: 4, decoration: BoxDecoration(color: p.line(.2), borderRadius: BorderRadius.circular(4))),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: p.tint(.14),
                border: Border.all(color: p.tint(.45)),
              ),
              child: Icon(Icons.mosque_rounded, size: 22, color: p.icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t(kPrayerKeys[widget.prayer]),
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
                const SizedBox(height: 2),
                Text(adhanClock(widget.time), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text2)),
              ]),
            ),
            _Sw(on: c.on, pal: p, onChanged: (v) => setState(() => c.on = v)),
          ]),
        ),
        const SizedBox(height: 14),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 6),
            children: [
              if (!widget.withAudio)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    t('إشعار بوقت الشروق، من غير أذان.'),
                    style: TextStyle(fontSize: 11.5, height: 1.5, color: p.dim),
                  ),
                ),
              if (c.on && widget.withAudio) ...[
                _label(t('المؤذن')),
                _search(),
                _chosen(),
                const SizedBox(height: 8),
                Container(
                  height: window,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: p.line(.08)),
                  ),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _person(list[i]),
                  ),
                ),
                const SizedBox(height: 16),
              ] else if (widget.withAudio)
                Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    t('الأذان مقفول لهذا الوقت. تقدر تفتحه في أي وقت.'),
                    style: TextStyle(fontSize: 11.5, height: 1.5, color: p.dim),
                  ),
                ),
              if (widget.withAudio) ...[
                _label(t('التنبيه قبل الصلاة')),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final n in const <int>[0, 5, 10, 15, 20, 30]) _leadChip(n),
                ]),
                const SizedBox(height: 10),
                _custom(),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
          child: SizedBox(
            width: double.infinity,
            child: InkWell(
              onTap: busy ? null : _save,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: p.accent),
                child: busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: p.onAccent),
                      )
                    : Text(t('حفظ'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.onAccent)),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
      );

  Widget _search() {
    return Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: p.line(.05),
        border: Border.all(color: p.line(.09)),
      ),
      child: Row(children: [
        Icon(Icons.search_rounded, size: 17, color: p.dim),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            style: TextStyle(fontSize: 12.5, color: p.text),
            cursorColor: p.accent,
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: t('ابحث عن مؤذن'),
              hintStyle: TextStyle(fontSize: 12, color: p.dim),
            ),
            onChanged: (v) => setState(() => q = v),
          ),
        ),
      ]),
    );
  }

  /// What is chosen right now, said out loud: the catalogue is long enough that
  /// the tick can be scrolled out of sight.
  Widget _chosen() {
    if (!c.on) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(children: [
        Icon(Icons.check_circle_rounded, size: 14, color: p.icon),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${c.muezzin.name} · ${c.track.title}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10.5, color: p.text2),
          ),
        ),
      ]),
    );
  }

  Widget _person(Muezzin m) {
    final i = kMuezzinin.indexOf(m);
    final picked = c.mu == i;
    final many = m.tracks.length > 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(children: [
        InkWell(
          onTap: () => setState(() => c.pick(i, 0)),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: picked ? p.tint(.13) : p.line(.035),
              border: Border.all(color: picked ? p.tint(.5) : p.line(.08)),
            ),
            child: Row(children: [
              Icon(picked ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  size: 17, color: picked ? p.icon : p.dim),
              const SizedBox(width: 9),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
                  // The second line is on every row, filled or not: a row with
                  // a subtitle beside a row without leaves one of them half
                  // empty, and the list reads uneven.
                  const SizedBox(height: 1),
                  Text(
                    m.sub.isNotEmpty
                        ? m.sub
                        : tp('{n} أذان', {'n': arDigits('${m.tracks.length}')}),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: p.dim),
                  ),
                ]),
              ),
              if (picked && !many)
                Text(m.tracks.first.title, style: TextStyle(fontSize: 9.5, color: p.text2)),
              const SizedBox(width: 4),
              // A rehearsal beside every muezzin: the real notification and the
              // real player, from the catalogue, changing nothing.
              InkWell(
                onTap: () async {
                  final idx = kMuezzinin.indexOf(m);
                  if (_previewing == idx) {
                    await AdhanPreview.i.stop();
                    return;
                  }
                  final tr = m.tracks[idx == c.mu ? c.ti : 0];
                  // The recitation player and the adhan player would otherwise
                  // both be heard at once.
                  audio.stop();
                  await AdhanPreview.i.start(
                    url: tr.url,
                    title: tr.title,
                    sub: m.name,
                    day: !p.dark,
                    // An audition is not the adhan: no card on top of it.
                    notify: false,
                  );
                },
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(
                    _previewing == i ? Icons.stop_circle_outlined : Icons.play_circle_outline_rounded,
                    size: 19,
                    color: _previewing == i ? p.accent : p.dim,
                  ),
                ),
              ),
            ]),
          ),
        ),
        if (picked && many)
          Padding(
            padding: const EdgeInsets.only(top: 6, right: 6, left: 6),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              for (var t2 = 0; t2 < m.tracks.length; t2++)
                InkWell(
                  onTap: () => setState(() => c.pick(c.mu, t2)),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: c.ti == t2 ? p.tint(.18) : p.line(.05),
                      border: Border.all(color: c.ti == t2 ? p.tint(.55) : p.line(.1)),
                    ),
                    child: Text(
                      _chipLabel(m.tracks[t2]),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: c.ti == t2 ? FontWeight.w800 : FontWeight.w600,
                        color: c.ti == t2 ? p.icon : p.text2,
                      ),
                    ),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }

  /// The title with the length after it, so two recordings that carry the same
  /// title can still be told apart.
  String _chipLabel(Track x) {
    final len = trackLength(x.url);
    return len.isEmpty ? x.title : '${x.title} · ${adhanDigits(len)}';
  }

  Widget _leadChip(int n) {
    final on = c.lead == n;
    return InkWell(
      onTap: () => _setLead(n),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          color: on ? p.tint(.16) : p.line(.04),
          border: Border.all(color: on ? p.tint(.55) : p.line(.09)),
        ),
        child: Text(
          n == 0 ? t('بدون تنبيه') : adhanDigits('$n'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: on ? FontWeight.w800 : FontWeight.w600,
            color: on ? p.icon : p.text2,
          ),
        ),
      ),
    );
  }

  Widget _custom() {
    return Row(children: [
      Container(
        width: 74,
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(13),
          color: p.line(.04),
          border: Border.all(color: p.line(.1)),
        ),
        child: TextField(
          controller: _lead,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text),
          cursorColor: p.accent,
          decoration: const InputDecoration(isDense: true, border: InputBorder.none),
          onChanged: (v) {
            final n = int.tryParse(v.trim()) ?? 0;
            if (n != c.lead) setState(() => c.lead = n.clamp(0, 180));
          },
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(t('دقائق'), style: TextStyle(fontSize: 11.5, color: p.text2)),
      ),
      if (c.lead > 0)
        Text(
          tp('فاضل {n} على {p}', <String, String>{
            'n': adhanMinutes(c.lead),
            'p': t(kPrayerKeys[widget.prayer]),
          }),
          style: TextStyle(fontSize: 10.5, color: p.dim),
        ),
    ]);
  }
}

/// The app's own switch: a pill that fills with the accent when it is on.
class _Sw extends StatelessWidget {
  const _Sw({required this.on, required this.pal, required this.onChanged});
  final bool on;
  final Pal pal;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = pal;
    return InkWell(
      onTap: () => onChanged(!on),
      borderRadius: BorderRadius.circular(20),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 50,
        height: 29,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: on ? p.tint(.35) : p.line(.1),
          border: Border.all(color: on ? p.tint(.6) : p.line(.16)),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 160),
          alignment: on ? Alignment.centerLeft : Alignment.centerRight,
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(shape: BoxShape.circle, color: on ? p.accent : p.dim),
          ),
        ),
      ),
    );
  }
}

/// The one-line summary a prayer row shows once it has an adhan: the muadhin's
/// name, or the minutes of warning, or both.
String adhanRowNote(AdhanChoice c) {
  if (c.quiet) return '';
  final parts = <String>[];
  if (c.on) parts.add(c.muezzin.name);
  if (c.lead > 0) parts.add(tp('قبل {n}', <String, String>{'n': adhanMinutes(c.lead)}));
  return parts.join(' · ');
}

/// Kept for the sheet's search field: the normalised needle, so a name typed
/// with or without hamza finds the same muezzin.
String normForSearch(String s) => normAr(s);
