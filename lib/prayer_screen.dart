/// The prayer-times screen: an animated mosque scene, the times themselves,
/// the next prayer with a countdown, and the settings that choose the place
/// and the calculation method.
///
/// The first time it opens it asks the system for the location and, in the
/// same breath, offers the two ways to answer: automatic (find me) or manual
/// (pick a country and a city). Both stay changeable later from the settings
/// button.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Card;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:timezone/timezone.dart' as tz;

import 'adhan_plan.dart';
import 'adhan_sheet.dart';
import 'i18n.dart';
import 'icon3d.dart';
import 'main.dart';
import 'prayer.dart';
import 'lighting.dart';
import 'prayer_header.dart';
import 'prayer_styles.dart';
import 'theme.dart';

/// Tests pin the clock here so the day, dawn and dusk scenes can be
/// photographed without waiting for the right hour.


/// Whether opening the screen asks the system for the location. Tests turn it
/// off so the first screen can be photographed without a platform dialog.
bool prayerAskOnOpen = true;

String _d(String s) {
  if (gLang != 'ar') return s;
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final v = int.tryParse(ch);
    b.write(v == null ? ch : ar[v]);
  }
  return b.toString();
}

String _clock(DateTime at) {
  final h24 = at.hour;
  final h = h24 % 12 == 0 ? 12 : h24 % 12;
  final m = at.minute.toString().padLeft(2, '0');
  final suffix = h24 < 12 ? t('ص') : t('م');
  return '${_d('$h:$m')} $suffix';
}

String _countdown(Duration d) {
  final total = d.inSeconds < 0 ? 0 : d.inSeconds;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  return _d('$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}');
}

class PrayerTimesPage extends StatefulWidget {
  const PrayerTimesPage({super.key, this.style = PrayerStyle.night});
  final PrayerStyle style;
  @override
  State<PrayerTimesPage> createState() => _PrayerTimesPageState();
}

class _PrayerTimesPageState extends State<PrayerTimesPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _anim =
      AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat();

  final PrayerSettings s = PrayerSettings();
  PrayerDay? today;
  PrayerDay? tomorrow;
  DateTime now = prayerNow();
  bool busy = false;
  bool ready = false;
  String? error;
  Timer? _tick;

  /// What each prayer does at its time: whose adhan, and how long before it to
  /// warn. Sunrise has no adhan, so it is not in the map.
  AdhanPlan adhan = AdhanPlan();

  /// What the phone currently allows, so the screen can say what to switch on
  /// instead of failing quietly.
  Map<String, bool> allow = <String, bool>{'notif': true, 'exact': true};

  /// What the phone itself reports about notifications: permission, the
  /// channels, exact alarms, battery, the next alarm, the last post. Read from
  /// the device, so the adhan screen can say what is wrong instead of guessing.
  Map<String, Object?> diag = const <String, Object?>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => now = prayerNow());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _anim.dispose();
    super.dispose();
  }

  /// Coming back from a settings screen is the whole point of the buttons, so
  /// every state on them is read again the moment the app is in front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) _reload();
  }

  Future<void> _reload() async {
    final st = await AdhanAlarms.status();
    final d = await AdhanAlarms.diag();
    if (!mounted) return;
    setState(() {
      allow = st;
      diag = d;
    });
    if (st['exact'] == true || st['notif'] == true) _syncAlarms();
  }

  Future<void> _boot() async {
    adhan = await AdhanPlan.load();
    final loaded = await PrayerSettings.load();
    if (!mounted) return;
    setState(() {
      s.place = loaded.place;
      s.method = loaded.method;
      s.hanafi = loaded.hanafi;
      ready = true;
    });
    if (s.place != null) {
      _compute();
      // A reader who has never chosen anything gets the five prayers on, which
      // is what he asked for; anyone who has chosen keeps his own choices.
      if (adhan.defaultsOnIfUntouched()) await adhan.save();
      _afterPlace();
    } else {
      // First open: ask the system for the location straight away. The chooser
      // is already on screen underneath, so a "no" leaves somewhere to go.
      if (prayerAskOnOpen) WidgetsBinding.instance.addPostFrameCallback((_) => _useMyLocation(silent: true));
    }
  }

  /// Everything that needs the place: the alarms for the coming days, and the
  /// one friendly ask for the notification permission.
  Future<void> _afterPlace() async {
    await _syncAlarms();
    final st = await AdhanAlarms.status();
    final d = await AdhanAlarms.diag();
    if (!mounted) return;
    setState(() {
      allow = st;
      diag = d;
    });
    // He asked for the app itself to ask, not only a button he has to find. So
    // opening this screen asks once, unless the phone has already stopped
    // showing the dialog, in which case asking again does nothing and the card
    // under it is the way through.
    if (st['notif'] == false && '${d['perm'] ?? ''}' != 'blocked') {
      await AdhanAlarms.markAsked();
      final ok = await AdhanAlarms.askNotifications();
      if (!mounted) return;
      setState(() => allow = <String, bool>{'notif': ok, 'exact': allow['exact'] ?? true});
      if (ok) {
        final d2 = await AdhanAlarms.diag();
        if (mounted) setState(() => diag = d2);
      }
    }
  }

  /// Whether the diagnostics are showing. Off until the title is held down.
  bool _diagOpen = false;

  /// Writes the coming days' alarms again: what the phone needs to fire the
  /// warning and the adhan with the app closed.
  Future<void> _syncAlarms() async {
    final place = s.place;
    if (place == null) return;
    await AdhanAlarms.sync(
      place: place,
      method: s.effectiveMethod(),
      hanafi: s.hanafi,
      plan: adhan,
      now: prayerNow(),
    );
  }

  Future<void> _openAdhan(int i, DateTime time) async {
    if (s.place == null) return;
    // The screen follows the hour on every ground: on a dark one through the
    // look's own skin, on a light one through the app's paper, which warms and
    // cools with the day instead of washing out.
    final pal = prayerScreenPal(context.p, skinOf(widget.style), _light);
    final ok = await showAdhanSheet(
      context,
      pal: pal,
      prayer: i,
      time: time,
      plan: adhan,
      withAudio: i != kSunrise,
      onSaved: () async {
        final c = adhan.by[i];
        if (c != null && c.on) await AdhanAudio.ensure(c);
        await adhan.save();
        await _syncAlarms();
      },
    );
    if (!mounted) return;
    setState(() {});
    if (ok && adhan.by[i]?.quiet == false) {
      final st = await AdhanAlarms.status();
      if (mounted) setState(() => allow = st);
    }
  }

  void _compute() {
    final place = s.place;
    if (place == null) return;
    // The place counts its own calendar day, which is not the phone's day when
    // the user picked a city in another country.
    final localNow = tz.TZDateTime.from(now, zoneOf(place));
    final day = DateTime(localNow.year, localNow.month, localNow.day);
    setState(() {
      today = computeDay(place, day, s.effectiveMethod(), hanafi: s.hanafi);
      tomorrow = computeDay(place, DateTime(day.year, day.month, day.day + 1), s.effectiveMethod(), hanafi: s.hanafi);
      error = null;
    });
  }

  Future<void> _useMyLocation({bool silent = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        setState(() => error = t('خدمة الموقع في الجهاز مقفولة'));
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        setState(() => error = t('من غير السماح بالموقع لازم تختار المدينة يدويًا'));
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 15)),
      );
      var tzName = 'UTC';
      try {
        tzName = (await FlutterTimezone.getLocalTimezone()).identifier;
      } catch (_) {}
      final place = PrayerPlace(label: t('موقعي الحالي'), lat: pos.latitude, lon: pos.longitude, tzName: tzName, auto: true);
      s.place = place;
      s.method = methodForTimezone(tzName);
      await s.save();
      if (!mounted) return;
      now = prayerNow();
      _compute();
      _afterPlace();
    } catch (_) {
      if (mounted) setState(() => error = t('تعذر تحديد الموقع، جرّب تاني أو اختار مدينة يدويًا'));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _pickCity() async {
    final cities = await loadCities();
    if (!mounted) return;
    final chosen = await showModalBottomSheet<CityEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CitySheet(cities: cities),
    );
    if (chosen == null || !mounted) return;
    s.place = PrayerPlace(
      label: chosen.label,
      lat: chosen.lat,
      lon: chosen.lon,
      tzName: chosen.tz,
      auto: false,
      country: chosen.countryCode,
    );
    s.method = methodForCountry(chosen.countryCode);
    await s.save();
    if (!mounted) return;
    now = prayerNow();
    _compute();
    _afterPlace();
  }

  Future<void> _openSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SettingsSheet(
        settings: s,
        onAuto: () {
          Navigator.pop(context);
          _useMyLocation();
        },
        onManual: () {
          Navigator.pop(context);
          _pickCity();
        },
        onChanged: () async {
          await s.save();
          if (!mounted) return;
          now = prayerNow();
          _compute();
          setState(() {});
        },
      ),
    );
  }

  /// The light right now, read off this place's own times: how bright the day
  /// is, how warm the low sun is, and how far along the day we are.
  SkyLight get _light {
    final t = today;
    if (t == null) return SkyLight(day: 0, warm: 0, arc: 0, at: now);
    return lightAt(now, t, tomorrow: tomorrow);
  }

  @override
  Widget build(BuildContext context) {
    // The screen's own chrome follows the same light as the rest of the app.
    // The same light the header uses: on a dark ground the look's skin, on a
    // light ground the app's paper warmed or cooled by the hour. Ink stays dark
    // on paper, so the names, the times and the countdown read all day.
    final p = prayerScreenPal(context.p, skinOf(widget.style), _light);
    final t0 = today;
    final nx = (t0 != null && tomorrow != null) ? nextAfter(t0, tomorrow!, now) : null;
    final page = Backdrop(
      child: Column(children: [
        TopBar(
          back: true,
          title: t('مواقيت الصلاة'),
          sub: s.place?.label,
          action: IconBox(icon: Icons.tune_rounded, onTap: _openSettings),
          // Held, not tapped: the diagnostics are his when he needs them and
          // out of the way when he does not.
          onTitleLongPress: () => setState(() => _diagOpen = !_diagOpen),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              _scene(p, nx),
              const SizedBox(height: 14),
              if (!ready)
                const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
              else if (s.place == null) ...[
                _chooser(p),
                if (error != null) _note(p, error!),
              ] else if (t0 == null)
                const Padding(padding: EdgeInsets.only(top: 30), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
              else ...[
                if (error != null) _note(p, error!),
                _nextCard(p, t0, nx),
                const SizedBox(height: 12),
                _placeRow(p),
                const SizedBox(height: 14),
                _timesList(p, t0, nx),
                _notifWarning(p),
                _diag(p),
                const SizedBox(height: 12),
                PrayerFooter(pal: p, style: widget.style),
              ],
            ],
          ),
        ),
      ]),
    );
    final body = widget.style == PrayerStyle.ornament
        ? OrnamentBackdrop(pal: p, t: _anim, child: page)
        : page;
    // The whole screen, backdrop included, wears this hour's palette: the
    // backdrop reads it from the theme, so at night the paper itself goes dark
    // instead of the ink turning pale on cream.
    return Theme(
      data: Theme.of(context).copyWith(extensions: <ThemeExtension<dynamic>>[p]),
      child: body,
    );
  }

  Widget _scene(Pal p, NextTime? nx) {
    return PrayerHeader(
      style: widget.style,
      overlay: nx == null
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: NextPrayerChip(nx),
            ),
    );
  }

  Widget _chooser(Pal p) {
    Widget option({required IconData icon, required String title, required String sub, required VoidCallback onTap, bool gold = false}) {
      return InkWell(
        onTap: busy ? null : onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: gold ? p.tint(.12) : p.line(.045),
            border: Border.all(color: gold ? p.tint(.45) : p.line(.1)),
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: gold ? p.tint(.2) : p.line(.06),
                border: Border.all(color: gold ? p.tint(.5) : p.line(.12)),
              ),
              child: Icon(icon, size: 21, color: gold ? p.icon : p.text2),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.text)),
                const SizedBox(height: 3),
                Text(sub, style: TextStyle(fontSize: 11.5, height: 1.35, color: p.text2)),
              ]),
            ),
            if (busy && gold)
              const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            else
              Icon(Icons.chevron_left_rounded, size: 20, color: gold ? p.icon : p.dim),
          ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 4),
      Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
        child: Text(t('منين نجيب المواقيت؟'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
      ),
      option(
        icon: Icons.my_location_rounded,
        title: t('تلقائي'),
        sub: t('نحدد مكانك من الموقع ونجيب المواقيت لوحدنا'),
        onTap: _useMyLocation,
        gold: true,
      ),
      const SizedBox(height: 10),
      option(
        icon: Icons.place_outlined,
        title: t('يدوي'),
        sub: t('تختار البلد والمدينة بنفسك، ونحفظهالك'),
        onTap: _pickCity,
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text(
          t('المواقيت بتتحسب على الجهاز، فبتشتغل من غير إنترنت بعد ما تحدد المكان.'),
          style: TextStyle(fontSize: 11.5, height: 1.5, color: p.dim),
        ),
      ),
    ]);
  }

  Widget _note(Pal p, String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: p.line(.05),
          border: Border.all(color: p.line(.1)),
        ),
        child: Row(children: [
          Icon(Icons.info_outline_rounded, size: 16, color: p.icon),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: TextStyle(fontSize: 11.5, height: 1.4, color: p.text2))),
        ]),
      ),
    );
  }

  /// The gold and ornament looks frame their cards; the night look stays flat.
  bool get _ornate => widget.style != PrayerStyle.night;

  TextStyle _num(Pal p, double size, {bool strong = true}) => TextStyle(
        fontSize: size,
        fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
        color: strong ? p.icon : p.text2,
        letterSpacing: .5,
        height: 1.1,
        fontFamily: widget.style == PrayerStyle.ornament ? 'AmiriQuran' : null,
      );

  Widget _nextCard(Pal p, PrayerDay day, NextTime? nx) {
    if (nx == null) return const SizedBox.shrink();
    final list = day.all;
    final prev = nx.tomorrow ? day.isha : (nx.index == 0 ? null : list[nx.index - 1]);
    final start = prev ?? nx.time.subtract(const Duration(hours: 6));
    final total = nx.time.difference(start).inSeconds;
    final done = now.difference(start).inSeconds;
    final frac = total <= 0 ? 0.0 : (done / total).clamp(0.0, 1.0);
    final left = nx.time.difference(now);

    final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.tint(.12),
            border: Border.all(color: p.tint(.5), width: _ornate ? 1.1 : .8),
          ),
          child: Icon(
            widget.style == PrayerStyle.ornament ? Icons.brightness_2_rounded : Icons.mosque_rounded,
            size: 21,
            color: p.icon,
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('الصلاة القادمة'), style: TextStyle(fontSize: 11, letterSpacing: .3, color: p.text2)),
            const SizedBox(height: 2),
            Text(t(kPrayerKeys[nx.index]),
                style: TextStyle(fontSize: widget.style == PrayerStyle.night ? 21 : 19, fontWeight: FontWeight.w800, color: p.text)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(_clock(nx.time), style: _num(p, widget.style == PrayerStyle.night ? 23 : 21)),
          if (nx.tomorrow) Text(t('غدًا'), style: TextStyle(fontSize: 10.5, color: p.text2)),
        ]),
      ]),
      const SizedBox(height: 18),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(t('باقي'), style: TextStyle(fontSize: 12, color: p.text2)),
        ),
        const SizedBox(width: 10),
        Text(_countdown(left), style: _num(p, widget.style == PrayerStyle.night ? 34 : 30)),
      ]),
      const SizedBox(height: 13),
      _progress(p, frac),
    ]);

    if (!_ornate) return Card(pad: 18, child: body);
    return OrnateFrame(pal: p, strong: true, pad: 18, child: body);
  }

  Widget _progress(Pal p, double frac) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Stack(children: [
        Container(height: 5, color: p.line(.10)),
        FractionallySizedBox(
          widthFactor: frac,
          child: Container(
            height: 5,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [p.accent.withValues(alpha: .75), p.icon]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _placeRow(Pal p) {
    return InkWell(
      onTap: _openSettings,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: p.line(.04),
          border: Border.all(color: _ornate ? p.tint(.22) : p.line(.09), width: .9),
        ),
        child: Row(children: [
          Icon(s.place?.auto == true ? Icons.my_location_rounded : Icons.place_outlined, size: 17, color: p.icon),
          const SizedBox(width: 9),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.place?.label ?? '', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 2),
              Text(t(s.place?.auto == true ? 'تلقائي' : 'يدوي'), style: TextStyle(fontSize: 10.5, color: p.dim)),
            ]),
          ),
          Icon(Icons.tune_rounded, size: 16, color: p.dim),
        ]),
      ),
    );
  }

  Widget _timesList(Pal p, PrayerDay day, NextTime? nx) {
    final list = day.all;
    return Column(children: [
      for (var i = 0; i < list.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: kAdhanPrayers.contains(i)
            ? InkWell(
                onTap: () => _openAdhan(i, list[i]),
                borderRadius: BorderRadius.circular(20),
                child: _timeRow(p, i, list[i], nx != null && !nx.tomorrow && nx.index == i),
              )
            : _timeRow(p, i, list[i], nx != null && !nx.tomorrow && nx.index == i),
        ),
    ]);
  }

  Widget _timeRow(Pal p, int i, DateTime time, bool isNext) {
    // The row carries the prayer's name and its time only: the muadhin line
    // under the name was a label that did nothing when tapped, so it is gone.
    // Tapping the row itself still opens that prayer's adhan sheet.
    final note = '';
    final row = Row(children: [
      PrayerRowArt(index: i, dark: p.dark),
      const SizedBox(width: 11),
      Text(t(kPrayerKeys[i]),
          style: TextStyle(fontSize: 14, fontWeight: isNext ? FontWeight.w800 : FontWeight.w600, color: p.text)),
      const SizedBox(width: 8),
      if (isNext && widget.style != PrayerStyle.night) Pill(t('الصلاة القادمة'), gold: true),
      const SizedBox(width: 6),
      Expanded(
        child: Text(note, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end,
            style: TextStyle(fontSize: 9.5, color: p.dim)),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 78,
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(_clock(time), style: _num(p, 15, strong: isNext)),
          ),
        ),
      ),
    ]);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: isNext
            ? LinearGradient(colors: [Color.alphaBlend(p.tint(_ornate ? .18 : .12), p.surface), Color.alphaBlend(p.tint(.04), p.surface)])
            : null,
        color: isNext ? null : p.line(.035),
        border: Border.all(
          color: isNext ? p.tint(_ornate ? .60 : .40) : (_ornate ? p.tint(.16) : p.line(.08)),
          width: isNext && _ornate ? 1.1 : .9,
        ),
      ),
      child: row,
    );
  }

  /// One plain line of what the phone says about notifications, so a phone
  /// that shows nothing can be read instead of guessed at. Every value comes
  /// from the device; the button posts one real notification and reads the
  /// answer back.
  Widget _diag(Pal p) {
    if (!_diagOpen) return const SizedBox.shrink();
    if (adhan.quiet) return const SizedBox.shrink();
    String v(String k) => '${diag[k] ?? '-'}';
    final at = diag['nextAt'];
    final next = (at is int && at > 0) ? _clock(DateTime.fromMillisecondsSinceEpoch(at)) : '-';
    final battery = diag['battery'] == true ? t('مستثنى من التحسين') : t('تحت التحسين');
    // The permission is reported as a word, not as the phone's own token, so
    // the line can be read on the screen it is written for.
    final permRaw = '${diag['perm'] ?? ''}';
    final permWord = permRaw == 'granted'
        ? t('متاح')
        : permRaw == 'blocked'
            ? t('مرفوض')
            : permRaw == 'denied'
                ? t('مش متاح')
                : '-';
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: p.line(.03),
        border: Border.all(color: p.line(.08)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          tp('إشعارات: {p} · القناة: {c} · القادم: {n} · آخر إرسال: {l}',
              {'p': permWord, 'c': '${v('chPre')} | ${v('chNext')}', 'n': next, 'l': v('last')}),
          style: TextStyle(fontSize: 10.5, height: 1.55, color: p.text2),
        ),
        const SizedBox(height: 3),
        const SizedBox(height: 3),
        Text(
          tp('مجدول: {a} أذان · {r} تنبيه', {'a': v('adhanArmed'), 'r': v('reminders')}),
          style: TextStyle(fontSize: 10.5, height: 1.55, color: p.text2),
        ),
        Row(children: [
          Expanded(
            child: Text(tp('الصلاة القادمة: {s}', {'s': v('strip')}),
                style: TextStyle(fontSize: 10.5, height: 1.55, color: p.text2)),
          ),
          InkWell(
            onTap: () async {
              final d = await AdhanAlarms.testNext();
              if (mounted) setState(() => diag = d);
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(t('جرّب إشعار الصلاة القادمة'),
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.icon)),
            ),
          ),
        ]),
        const SizedBox(height: 5),
        Row(children: [
          Expanded(
            child: Text(tp('البطارية: {b}', {'b': battery}),
                style: TextStyle(fontSize: 10.5, height: 1.5, color: p.text2)),
          ),
          InkWell(
            onTap: () async {
              final d = await AdhanAlarms.test();
              if (mounted) setState(() => diag = d);
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(t('جرّب إشعار الآن'),
                  style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.icon)),
            ),
          ),
        ]),
        // The three permissions live in here with the rest of the phone's own
        // answers: he asked for a clean screen, not for fewer ways through.
        _perms(p),
      ]),
    );
  }

  /// One line, and only when the phone is actually holding the app's
  /// notifications back. The rest of what the phone decides stays behind the
  /// held title, and battery saving never raises a warning of its own.
  Widget _notifWarning(Pal p) {
    if (adhan.quiet) return const SizedBox.shrink();
    if (!notifOff(diag)) return const SizedBox.shrink();
    return InkWell(
      onTap: () async {
        await AdhanAlarms.openNotifSettings();
        await _reload();
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: p.tint(.10),
          border: Border.all(color: p.tint(.35)),
        ),
        child: Row(children: [
          Icon(Icons.notifications_off_outlined, size: 15, color: p.icon),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t('الإشعارات مقفولة. عشان تسمع الأذان في وقته، لازم تسمح بيها للتطبيق.'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: p.text2),
            ),
          ),
          const SizedBox(width: 8),
          Text(t('افتح إعدادات الإشعارات'),
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.icon)),
        ]),
      ),
    );
  }

  /// The three things the adhan needs from the phone, each with its own button
  /// and a line under it saying where it stands. He asked for a button he
  /// presses to allow notifications instead of hunting through settings, so
  /// nothing here is a sentence he has to act on himself.
  Widget _perms(Pal p) {
    if (adhan.quiet) return const SizedBox.shrink();
    final perm = '${diag['perm'] ?? 'granted'}';
    final exact = diag['exact'] == true;
    final battery = diag['battery'] == true;
    final notifWord = perm == 'granted'
        ? t('متاح')
        : perm == 'blocked'
            ? t('مرفوض')
            : t('مش متاح');

    Widget row({
      required String label,
      required String state,
      required bool ok,
      required Future<void> Function() onTap,
    }) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 3),
              Row(children: [
                Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded,
                    size: 13, color: ok ? p.accent : p.icon),
                const SizedBox(width: 5),
                Text(state, style: TextStyle(fontSize: 11, color: ok ? p.accent : p.dim)),
              ]),
            ]),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: ok ? p.line(.05) : p.tint(.2),
                border: Border.all(color: ok ? p.line(.12) : p.tint(.55)),
              ),
              child: Icon(ok ? Icons.check_rounded : Icons.chevron_left_rounded,
                  size: 18, color: ok ? p.dim : p.icon),
            ),
          ),
        ]),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: p.line(.03),
        border: Border.all(color: p.line(.08)),
      ),
      child: Column(children: [
        row(
          label: t('اسمح بالإشعارات'),
          state: notifWord,
          ok: perm == 'granted',
          onTap: () async {
            if (perm == 'granted') {
              await AdhanAlarms.openNotifSettings();
            } else if (perm == 'blocked') {
              // The dialog will not come back after a final refusal, so the
              // app's own switch is the only door left.
              await AdhanAlarms.openNotifSettings();
            } else {
              final ok2 = await AdhanAlarms.askNotifications();
              if (!ok2) await AdhanAlarms.openNotifSettings();
            }
            await _reload();
          },
        ),
        Divider(height: 1, color: p.line(.07)),
        row(
          label: t('اسمح بالمنبهات الدقيقة'),
          state: exact ? t('متاح') : t('مش متاح'),
          ok: exact,
          onTap: () async {
            await AdhanAlarms.openExactSettings();
            await _reload();
          },
        ),
        Divider(height: 1, color: p.line(.07)),
        row(
          label: t('شيل توفير الطاقة'),
          state: battery ? t('متاح') : t('مش متاح'),
          ok: battery,
          onTap: () async {
            await AdhanAlarms.openBatterySettings();
            await _reload();
          },
        ),
      ]),
    );
  }

}

void _crescent(Canvas canvas, Offset centre, double r, Color color) {
  final outer = Path()..addOval(Rect.fromCircle(center: centre, radius: r));
  final bite = Path()..addOval(Rect.fromCircle(center: centre.translate(r * .62, -r * .28), radius: r * .92));
  canvas.drawPath(Path.combine(PathOperation.difference, outer, bite), Paint()..color = color);
}

enum _Phase { dawn, day, dusk, night }

class _ScenePainter extends CustomPainter {
  _ScenePainter({required this.p, required this.phase, required this.t});
  final Pal p;
  final _Phase phase;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final a = t * 2 * math.pi;

    final (Color top, Color bottom) = switch (phase) {
      _Phase.night => (const Color(0xFF050B14), const Color(0xFF13324A)),
      _Phase.dawn => (const Color(0xFF2A2350), const Color(0xFFE9A06A)),
      _Phase.day => (const Color(0xFF1F5A8C), const Color(0xFF9AC8DC)),
      _Phase.dusk => (const Color(0xFF3B1F3F), const Color(0xFFE07A46)),
    };
    final night = phase == _Phase.night ? 1.0 : (phase == _Phase.dusk ? .55 : 0.0);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [top, bottom]).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Stars.
    if (night > 0) {
      final rnd = math.Random(7);
      for (var i = 0; i < 30; i++) {
        final x = rnd.nextDouble() * w;
        final y = rnd.nextDouble() * h * 0.62;
        final tw = .45 + .55 * (0.5 + 0.5 * math.sin(a * 1.6 + i * 1.7));
        canvas.drawCircle(
          Offset(x, y),
          .6 + rnd.nextDouble() * .9,
          Paint()..color = Colors.white.withValues(alpha: .75 * tw * night),
        );
      }
    }

    // Sun or moon.
    final orb = Offset(w * .78, h * .26);
    final orbColor = night > .5 ? const Color(0xFFF3ECD5) : (phase == _Phase.day ? const Color(0xFFFFF2C8) : const Color(0xFFFFD08A));
    canvas.drawCircle(
      orb,
      22,
      Paint()
        ..color = orbColor.withValues(alpha: .35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    if (night > .5) {
      final moon = Path()..addOval(Rect.fromCircle(center: orb, radius: 11));
      final bite = Path()..addOval(Rect.fromCircle(center: orb.translate(6.5, -3.5), radius: 10));
      canvas.drawPath(Path.combine(PathOperation.difference, moon, bite), Paint()..color = orbColor);
    } else {
      canvas.drawCircle(orb, 11, Paint()..color = orbColor);
    }

    // Rising light motes.
    for (var i = 0; i < 9; i++) {
      final prog = (t + i / 9) % 1.0;
      final y = h * .74 - prog * h * .52;
      final x = w * .30 + w * .40 * math.sin(i * 1.9 + a * .25);
      final alpha = (.55 * math.sin(prog * math.pi)).clamp(0.0, 1.0);
      canvas.drawCircle(Offset(x, y), 1.6, Paint()..color = p.icon.withValues(alpha: alpha * .8));
    }

    // The mosque: a dark silhouette against the sky, with the accent only on
    // the rim light, the finials and the lit arches.
    final silhouette = Color.alphaBlend(p.tint(.10), const Color(0xFF04070C));
    final horizon = h * .80;
    final body = Paint()..color = silhouette;

    // The ground the mosque stands on.
    final ground = Rect.fromLTWH(0, horizon, w, h - horizon);
    canvas.drawRect(
      ground,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [silhouette, Color.alphaBlend(Colors.black.withValues(alpha: .5), silhouette)],
        ).createShader(ground),
    );

    // Warm light gathering behind the dome.
    final halo = Rect.fromCircle(center: Offset(w * .5, horizon * .92), radius: w * .40);
    canvas.drawCircle(
      halo.center,
      halo.width / 2,
      Paint()
        ..shader = RadialGradient(colors: [
          p.icon.withValues(alpha: .13 + .04 * math.sin(a)),
          p.icon.withValues(alpha: .05),
          Colors.transparent,
        ], stops: const [0, .45, 1]).createShader(halo),
    );

    // Low wings either side of the hall.
    canvas.drawRect(Rect.fromLTWH(w * .13, h * .69, w * .18, horizon - h * .69), body);
    canvas.drawRect(Rect.fromLTWH(w * .69, h * .69, w * .18, horizon - h * .69), body);

    // The hall.
    final hallTop = h * .565;
    canvas.drawRect(Rect.fromLTWH(w * .30, hallTop, w * .40, horizon - hallTop), body);
    canvas.drawRect(Rect.fromLTWH(w * .288, hallTop - h * .014, w * .424, h * .016), body);

    // Drum and dome.
    canvas.drawRect(Rect.fromLTWH(w * .335, hallTop - h * .036, w * .33, h * .024), body);
    final domeTop = h * .30;
    final domeBase = hallTop - h * .034;
    final dome = Path()
      ..moveTo(w * .333, domeBase)
      ..cubicTo(w * .345, h * .40, w * .415, domeTop, w * .50, domeTop)
      ..cubicTo(w * .585, domeTop, w * .655, h * .40, w * .667, domeBase)
      ..close();
    canvas.drawPath(dome, body);

    // The finial above the dome.
    canvas.drawRect(Rect.fromLTWH(w * .4985, domeTop - h * .052, w * .003, h * .052), body);
    _crescent(canvas, Offset(w * .50, domeTop - h * .060), h * .020, p.icon.withValues(alpha: .92));

    // Two minarets, each with balconies, a pointed cap and its own crescent.
    for (final cx in <double>[w * .205, w * .795]) {
      final mw = w * .036;
      final top = h * .315;
      canvas.drawRect(Rect.fromLTWH(cx - mw / 2, top, mw, horizon - top), body);
      for (final by in <double>[h * .40, h * .485]) {
        canvas.drawRect(Rect.fromLTWH(cx - mw * 1.05, by, mw * 2.1, h * .016), body);
      }
      final cap = Path()
        ..moveTo(cx - mw * .62, top)
        ..quadraticBezierTo(cx, top - h * .058, cx + mw * .62, top)
        ..close();
      canvas.drawPath(cap, body);
      canvas.drawRect(Rect.fromLTWH(cx - w * .0018, top - h * .072, w * .0036, h * .018), body);
      canvas.drawCircle(Offset(cx, top - h * .076), w * .006, Paint()..color = p.icon.withValues(alpha: .85));
    }

    // The lit arches, breathing gently.
    final glow = .42 + .16 * math.sin(a);
    for (var i = 0; i < 5; i++) {
      final big = i == 2;
      final cx = w * (.335 + i * .0825);
      final halfW = w * (big ? .040 : .030);
      final archTop = horizon - h * (big ? .175 : .135);
      final arch = Path()
        ..moveTo(cx - halfW, horizon)
        ..lineTo(cx - halfW, archTop)
        ..quadraticBezierTo(cx, archTop - h * (big ? .085 : .065), cx + halfW, archTop)
        ..lineTo(cx + halfW, horizon)
        ..close();
      canvas.drawPath(
        arch,
        Paint()
          ..color = p.icon.withValues(alpha: glow * .55)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawPath(arch, Paint()..color = p.icon.withValues(alpha: glow * .9));
    }

    // Rim light along the dome, strongest on its lit side.
    canvas.drawPath(
      dome,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            p.icon.withValues(alpha: .0),
            p.icon.withValues(alpha: .75),
            p.icon.withValues(alpha: .0),
          ],
        ).createShader(Rect.fromLTWH(w * .333, domeTop, w * .334, domeBase - domeTop)),
    );

    // A thin line where the sky meets the ground.
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, w, 1),
      Paint()..color = p.icon.withValues(alpha: .18),
    );
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) => old.t != t || old.phase != phase || old.p.key != p.key;
}

/// The manual place picker: the country and city list that ships with the app.
class _CitySheet extends StatefulWidget {
  const _CitySheet({required this.cities});
  final List<CityEntry> cities;
  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  final TextEditingController _q = TextEditingController();
  String q = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final results = widget.cities.where((c) => c.matches(q)).take(60).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .82,
      maxChildSize: .95,
      minChildSize: .5,
      builder: (ctx, scroll) => Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: p.line(.1)),
        ),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 42, height: 4, decoration: BoxDecoration(color: p.line(.2), borderRadius: BorderRadius.circular(4))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Row(children: [
              Icon(Icons.place_outlined, size: 18, color: p.icon),
              const SizedBox(width: 8),
              Text(t('اختيار المدينة'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _q,
              onChanged: (v) => setState(() => q = v.trim()),
              style: TextStyle(color: p.text, fontSize: 12.5),
              decoration: InputDecoration(
                hintText: t('ابحث عن مدينة'),
                hintStyle: TextStyle(color: p.dim),
                prefixIcon: Icon(Icons.search_rounded, color: p.icon, size: 18),
                filled: true,
                fillColor: p.line(.05),
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: results.isEmpty
                ? Center(child: Text(t('لا نتائج'), style: TextStyle(color: p.dim, fontSize: 12.5)))
                : ListView.builder(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 24),
                    itemCount: results.length,
                    itemBuilder: (_, i) {
                      final c = results[i];
                      return InkWell(
                        onTap: () => Navigator.pop(context, c),
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
                          child: Row(children: [
                            Icon(Icons.location_city_rounded, size: 16, color: p.dim),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  flagOf(c.countryCode),
                                  const SizedBox(width: 7),
                                  Expanded(child: Text(c.ar, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text))),
                                ]),
                                if (c.en.isNotEmpty)
                                  Text('${c.en} · ${c.countryAr}', style: TextStyle(fontSize: 10.5, color: p.dim)),
                              ]),
                            ),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Settings: the same two ways to choose the place, plus the calculation
/// method and the asr school.
class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({required this.settings, required this.onAuto, required this.onManual, required this.onChanged});
  final PrayerSettings settings;
  final VoidCallback onAuto, onManual;
  final Future<void> Function() onChanged;
  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  bool _strip = true;

  @override
  void initState() {
    super.initState();
    _strip = prefs?.getBool(kNextStripKey) ?? true;
    // The phone is the one that knows: a fresh install answers from its own
    // flag, and a phone that never had the line reads as off.
    AdhanAlarms.nextStrip().then((on) {
      if (!mounted || on == _strip) return;
      setState(() => _strip = on);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final s = widget.settings;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .78,
      maxChildSize: .95,
      minChildSize: .45,
      builder: (ctx, scroll) => Container(
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: p.line(.1)),
        ),
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [
            Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: p.line(.2), borderRadius: BorderRadius.circular(4)))),
            const SizedBox(height: 16),
            Text(t('الإعدادات'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 12),
            _choice(
              p,
              title: t('تلقائي'),
              sub: t('نحدد مكانك من الموقع'),
              selected: s.place?.auto == true,
              onTap: widget.onAuto,
            ),
            const SizedBox(height: 8),
            _choice(
              p,
              title: t('يدوي'),
              sub: s.place != null && s.place!.auto == false ? s.place!.label : t('تختار البلد والمدينة'),
              selected: s.place != null && s.place!.auto == false,
              onTap: widget.onManual,
            ),
            const SizedBox(height: 18),
            Text(t('طريقة الحساب'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 8),
            for (final m in PMethod.values)
              InkWell(
                onTap: () async {
                  s.method = m;
                  await widget.onChanged();
                  if (mounted) setState(() {});
                },
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
                  child: Row(children: [
                    Icon(
                      s.effectiveMethod() == m ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: s.effectiveMethod() == m ? p.icon : p.dim,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(t(kMethodLabel[m]!), style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
                        Text(kMethodAuthority[m]!, style: TextStyle(fontSize: 9.5, color: p.dim)),
                      ]),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                color: p.line(.04),
                border: Border.all(color: p.line(.09)),
              ),
              child: Row(children: [
                Icon(Icons.notifications_active_outlined, size: 18, color: _strip ? p.icon : p.dim),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(t('إشعار الصلاة القادمة'),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
                    const SizedBox(height: 2),
                    Text(t('في شريط الإشعارات طول اليوم'),
                        style: TextStyle(fontSize: 10.5, color: p.dim)),
                  ]),
                ),
                Switch(
                  value: _strip,
                  onChanged: (v) async {
                    setState(() => _strip = v);
                    await prefs?.setBool(kNextStripKey, v);
                    final on = await AdhanAlarms.setNextStrip(v);
                    if (mounted && on != v) setState(() => _strip = on);
                  },
                ),
              ]),
            ),
            const SizedBox(height: 14),
            Text(t('المذهب'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: _madhab(p, t('شافعي'), !s.hanafi, () async {
                s.hanafi = false;
                await widget.onChanged();
                if (mounted) setState(() {});
              })),
              const SizedBox(width: 8),
              Expanded(child: _madhab(p, t('حنفي'), s.hanafi, () async {
                s.hanafi = true;
                await widget.onChanged();
                if (mounted) setState(() {});
              })),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _choice(Pal p, {required String title, required String sub, required bool selected, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: selected ? p.tint(.12) : p.line(.04),
          border: Border.all(color: selected ? p.tint(.45) : p.line(.09)),
        ),
        child: Row(children: [
          Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded, size: 18, color: selected ? p.icon : p.dim),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(height: 2),
              Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10.5, color: p.dim)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _madhab(Pal p, String label, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 11),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: selected ? p.tint(.15) : p.line(.04),
          border: Border.all(color: selected ? p.tint(.5) : p.line(.09)),
        ),
        child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: selected ? p.icon : p.text2)),
      ),
    );
  }
}

/// The six states as small three dimensional objects, in the same material as
/// the home tile art: gold on the dark themes, deeper bronze on the light ones.
/// No badge and no animation, the object itself carries the state.
const List<String> kRowArt = <String>['fajr', 'sunrise', 'dhuhr', 'asr', 'maghrib', 'isha'];

class PrayerRowArt extends StatelessWidget {
  const PrayerRowArt({super.key, required this.index, required this.dark, this.size = 34});

  final int index;
  final bool dark;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = kRowArt[index.clamp(0, kRowArt.length - 1)];
    // The modelled set covers five of the six states; sunrise keeps the old
    // object until its own model arrives.
    if (name != 'sunrise') return icon3d(name, size, context.p, frame: false);
    // Sunrise has no modelled picture yet; the old bronze object on a pale card
    // read as a smudge, so the row carries no picture until its own model
    // arrives rather than a mismatched one.
    if (!dark) return SizedBox(width: size, height: size);
    final art = Image.asset(
      'assets/icons/prayer/${dark ? 'gold' : 'bronze'}/$name.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
    if (dark) return art;
    // The bronze art is cream and gold: on a pale card it was almost invisible,
    // so there it is drawn in the theme's own ink. Dark grounds keep the lit
    // art as it is.
    return ColorFiltered(
      colorFilter: ColorFilter.mode(context.p.accent, BlendMode.srcIn),
      child: art,
    );
  }
}

/// Whether the phone is holding the app's notifications back. Only its own "no"
/// counts: a reading that has not arrived yet is not a warning, and battery
/// saving never raises one.
bool notifOff(Map<String, Object?> diag) {
  final perm = '${diag['perm'] ?? ''}';
  return perm == 'blocked' || perm == 'denied';
}
