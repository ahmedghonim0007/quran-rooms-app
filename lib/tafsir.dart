import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'i18n.dart';
import 'quran_text.dart';
import 'theme.dart';

/// التفسير الميسر, the King Fahd Complex edition, read from the Quran.com API
/// (resource 16). Their developer terms allow an app to show this text and
/// forbid bundling or long storage, so nothing is shipped inside the app: an
/// ayah's tafsir is fetched when he reaches it, a few ahead of him, and kept
/// for at most a week before it is fetched again.
class Tafsir {
  Tafsir._();
  static final Tafsir i = Tafsir._();

  static const String _host = 'https://api.quran.com/api/v4/tafsirs/16/by_ayah/';
  static const Duration _keep = Duration(days: 7);
  static const String _key = 'tafsir_muyassar_v1';

  final Map<String, String> _mem = <String, String>{};
  final Set<String> _busy = <String>{};
  final Map<String, DateTime> _at = <String, DateTime>{};
  bool _loaded = false;

  Future<void> _loadDisk() async {
    if (_loaded) return;
    _loaded = true;
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final now = DateTime.now();
      m.forEach((k, v) {
        final at = DateTime.tryParse((v as Map)['at'] as String? ?? '');
        final text = (v)['t'] as String? ?? '';
        if (at == null || text.isEmpty) return;
        if (now.difference(at) > _keep) return;
        _mem[k] = text;
        _at[k] = at;
      });
    } catch (_) {
      // A cache we cannot read is simply a cache we do not have.
    }
  }

  Future<void> _saveDisk() async {
    final p = await SharedPreferences.getInstance();
    final out = <String, dynamic>{};
    _mem.forEach((k, v) {
      final at = _at[k];
      if (at == null) return;
      out[k] = {'t': v, 'at': at.toIso8601String()};
    });
    await p.setString(_key, jsonEncode(out));
  }

  String? cached(int surah, int ayah) => _mem['$surah:$ayah'];

  /// The tafsir for one ayah, from the cache when it is there and still
  /// inside the week the terms allow, from the API otherwise. Returns null
  /// when there is no connection, so the screen can say so instead of showing
  /// an empty box.
  Future<String?> get(int surah, int ayah) async {
    await _loadDisk();
    final k = '$surah:$ayah';
    final hit = _mem[k];
    if (hit != null) return hit;
    if (_busy.contains(k)) return null;
    _busy.add(k);
    try {
      final res = await http
          .get(Uri.parse('$_host$surah:$ayah'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      final text = (body['tafsir'] as Map?)?['text'] as String?;
      if (text == null || text.trim().isEmpty) return null;
      // Shown exactly as the API returns it, only the markup it wraps the
      // text in is dropped, never a word.
      final clean = text.replaceAll(RegExp(r'<[^>]*>'), '').trim();
      _mem[k] = clean;
      _at[k] = DateTime.now();
      await _saveDisk();
      return clean;
    } catch (_) {
      return null;
    } finally {
      _busy.remove(k);
    }
  }
}

/// One ayah and its tafsir, and the next one below it, all the way through the
/// Quran: he keeps scrolling and reading.
class TafsirScreen extends StatefulWidget {
  const TafsirScreen({
    super.key,
    required this.quran,
    required this.surah,
    required this.ayah,
  });

  final QuranText quran;
  final int surah;
  final int ayah;

  @override
  State<TafsirScreen> createState() => _TafsirScreenState();
}

class _TafsirScreenState extends State<TafsirScreen> {
  late QuranText _quran;
  final List<({int surah, int ayah})> _all = <({int surah, int ayah})>[];
  final ScrollController _scroll = ScrollController();
  int _start = 0;

  @override
  void initState() {
    super.initState();
    _quran = widget.quran;
    for (var s = 1; s <= 114; s++) {
      final n = _quran.ayahCount(s);
      for (var a = 1; a <= n; a++) {
        _all.add((surah: s, ayah: a));
      }
    }
    _start = _all.indexWhere(
      (x) => x.surah == widget.surah && x.ayah == widget.ayah,
    );
    if (_start < 0) _start = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefetch());
  }

  /// Reading without a connection is what he asked for, and the week the terms
  /// allow is the room we have: pull the surah he opened, one ayah at a time
  /// and gently, so it is already there next time.
  Future<void> _prefetch() async {
    final at = _all[_start];
    final n = _quran.ayahCount(at.surah);
    var done = 0;
    for (var a = at.ayah; a <= n && done < 40; a++) {
      if (!mounted) return;
      if (Tafsir.i.cached(at.surah, a) != null) continue;
      await Tafsir.i.get(at.surah, a);
      done++;
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
  }

  Future<void> _jump() async {
    final p = context.p;
    final chosen = await showModalBottomSheet<({int surah, int ayah})>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _TafsirJumpSheet(quran: _quran),
    );
    if (chosen == null || !mounted) return;
    final i = _all.indexWhere(
      (x) => x.surah == chosen.surah && x.ayah == chosen.ayah,
    );
    if (i < 0) return;
    setState(() => _start = i);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          backgroundColor: p.bg,
          elevation: 0,
          title: Text(
            t('التفسير الميسر'),
            style: TextStyle(fontSize: 16, color: p.text),
          ),
          iconTheme: IconThemeData(color: p.icon),
          actions: [
            IconButton(
              icon: const Icon(Icons.search_rounded, size: 20),
              tooltip: t('انتقل إلى آية'),
              onPressed: _jump,
            ),
          ],
        ),
        body: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
          itemCount: _all.length - _start,
          itemBuilder: (_, i) {
            final at = _all[_start + i];
            return _AyahTafsir(
              surah: at.surah,
              ayah: at.ayah,
              text: _quran.ayah(at.surah, at.ayah),
            );
          },
        ),
      ),
    );
  }
}

class _AyahTafsir extends StatefulWidget {
  const _AyahTafsir({
    required this.surah,
    required this.ayah,
    required this.text,
  });

  final int surah, ayah;
  final String text;

  @override
  State<_AyahTafsir> createState() => _AyahTafsirState();
}

class _AyahTafsirState extends State<_AyahTafsir> {
  String? _tafsir;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _tafsir = Tafsir.i.cached(widget.surah, widget.ayah);
    if (_tafsir == null) _fetch();
  }

  Future<void> _fetch() async {
    final got = await Tafsir.i.get(widget.surah, widget.ayah);
    if (!mounted) return;
    setState(() {
      _tafsir = got;
      _failed = got == null;
    });
  }

  /// What leaves the app when he copies or shares: the ayah, its tafsir when
  /// it is there, and where it is from.
  String get _passage {
    final ref = '${kSurahs[widget.surah - 1]} · ${arDigits(widget.ayah)}';
    final taf = _tafsir;
    return taf == null ? '${widget.text}\n\n$ref' : '${widget.text}\n\n$taf\n\n$ref';
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _passage));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t('تم النسخ')), duration: const Duration(milliseconds: 1400)),
    );
  }

  Future<void> _share() async {
    await SharePlus.instance.share(ShareParams(text: _passage));
  }

  Widget _icon(IconData icon, String tip, VoidCallback onTap) {
    final p = context.p;
    return IconButton(
      icon: Icon(icon, size: 17, color: p.dim),
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      onPressed: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line(.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: p.raised,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${kSurahs[widget.surah - 1]} · ${arDigits(widget.ayah)}',
                  style: TextStyle(fontSize: 10.5, color: p.dim),
                ),
              ),
              const Spacer(),
              _icon(Icons.copy_rounded, t('نسخ'), _copy),
              _icon(Icons.ios_share_rounded, t('مشاركة'), _share),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            widget.text,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: 20,
              height: 1.9,
              color: p.text,
            ),
          ),
          const SizedBox(height: 8),
          Divider(color: p.line(.10), height: 1),
          const SizedBox(height: 8),
          if (_tafsir != null)
            Text(
              _tafsir!,
              textDirection: TextDirection.rtl,
              style: TextStyle(fontSize: 13.5, height: 1.75, color: p.text2),
            )
          else if (_failed)
            Row(
              children: [
                Expanded(
                  child: Text(
                    t('تعذر جلب التفسير، تحقق من الاتصال'),
                    style: TextStyle(fontSize: 12, color: p.dim),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() => _failed = false);
                    _fetch();
                  },
                  child: Text(t('إعادة'), style: TextStyle(fontSize: 12, color: p.accent)),
                ),
              ],
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 1.6, color: p.dim),
                ),
                const SizedBox(width: 8),
                Text(
                  t('جارٍ الجلب'),
                  style: TextStyle(fontSize: 12, color: p.dim),
                ),
              ],
            ),
          const SizedBox(height: 6),
          Text(
            t('المصدر: التفسير الميسر، مجمع الملك فهد'),
            style: TextStyle(fontSize: 9.5, color: p.dim.withValues(alpha: .8)),
          ),
        ],
      ),
    );
  }
}

/// Where to go in the tafsir: pick a surah, then the ayah inside it.
class _TafsirJumpSheet extends StatefulWidget {
  const _TafsirJumpSheet({required this.quran});
  final QuranText quran;
  @override
  State<_TafsirJumpSheet> createState() => _TafsirJumpSheetState();
}

class _TafsirJumpSheetState extends State<_TafsirJumpSheet> {
  String q = '';
  int? open;

  static String _n(String s) => s
      .replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll(RegExp(r'\s+'), '');

  @override
  Widget build(BuildContext context) {
    final c = context.p;
    final s = open;
    return SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: s == null ? _surahs(c) : _ayahs(c, s),
      ),
    );
  }

  Widget _surahs(Pal c) {
    final nq = _n(q.trim());
    final idx = <int>[
      for (var i = 0; i < 114; i++)
        if (nq.isEmpty || _n(kSurahsVowelled[i]).contains(nq)) i,
    ];
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: TextField(
          onChanged: (v) => setState(() => q = v),
          style: TextStyle(color: c.text, fontSize: 12.5),
          decoration: InputDecoration(
            hintText: t('ابحث عن سورة'),
            hintStyle: TextStyle(color: c.dim),
            prefixIcon: Icon(Icons.search_rounded, color: c.icon, size: 18),
            filled: true,
            fillColor: c.line(.05),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.line(.11))),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.line(.11))),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.tint(.55))),
          ),
        ),
      ),
      Expanded(
        child: ListView.builder(
          itemCount: idx.length,
          itemBuilder: (_, i) {
            final s = idx[i] + 1;
            return InkWell(
              onTap: () => setState(() => open = s),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                child: Text(kSurahs[s - 1], style: TextStyle(fontSize: 13, color: c.text)),
              ),
            );
          },
        ),
      ),
    ]);
  }

  Widget _ayahs(Pal c, int surah) {
    final n = widget.quran.ayahCount(surah);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 2),
        child: Row(children: [
          IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: c.icon, size: 20),
            onPressed: () => setState(() => open = null),
          ),
          Expanded(child: Text(kSurahs[surah - 1], style: TextStyle(fontSize: 14, color: c.text))),
        ]),
      ),
      Expanded(
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
          ),
          itemCount: n,
          itemBuilder: (_, i) {
            final a = i + 1;
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => Navigator.pop(context, (surah: surah, ayah: a)),
              child: Container(
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: c.raised,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.line(.08)),
                ),
                child: Text(arDigits(a), style: TextStyle(fontSize: 12.5, color: c.text2)),
              ),
            );
          },
        ),
      ),
    ]);
  }
}
