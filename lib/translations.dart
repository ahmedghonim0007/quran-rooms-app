import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

/// One published translation, exactly as QuranEnc.com issued it: its own
/// metadata, and the ayah text keyed «سورة:آية» the way the mushaf's lines are.
/// Nothing in here is edited, shortened or reworded.
class TranslationEdition {
  const TranslationEdition({required this.meta, required this.ayahs, required this.info});

  final Map<String, dynamic> meta;
  final Map<String, dynamic> ayahs;

  /// The edition's original information block, kept as it came.
  final String info;

  String get iso => (meta['iso'] as String?) ?? '';
  String get language => (meta['language'] as String?) ?? '';
  String get direction => (meta['direction'] as String?) ?? 'ltr';
  bool get isRtl => direction == 'rtl';
  String get translator => (meta['translator'] as String?) ?? '';
  String get publisher => (meta['publisher'] as String?) ?? '';
  String get credit => (meta['credit'] as String?) ?? '';
  String get version => (meta['version'] as String?) ?? '';
  String get lastUpdate => (meta['last_update'] as String?) ?? '';
  String get source => (meta['source'] as String?) ?? 'QuranEnc.com';
  String get sourceUrl => (meta['source_url'] as String?) ?? '';
  String get license => (meta['license'] as String?) ?? '';

  /// The translation of one ayah, or null when this edition has none for it.
  String? text(String key) {
    final e = ayahs[key];
    if (e is Map) return (e['t'] as String?)?.trim();
    if (e is String) return e.trim();
    return null;
  }

  /// The ayah's footnotes, if the edition carries any. Empty is the norm.
  List<String> notes(String key) {
    final e = ayahs[key];
    if (e is! Map) return const <String>[];
    final f = e['f'];
    if (f is List) return [for (final x in f) x.toString()];
    if (f is String && f.trim().isNotEmpty) return [f];
    return const <String>[];
  }
}

/// The five editions that ship inside the app, and the one in use. A file is
/// read the first time its language is asked for and then kept: opening the
/// mushaf never loads five files at once, and nothing here touches the network.
class Translations {
  Translations._();
  static final Translations i = Translations._();

  static const String prefsKey = 'mushaf_translation_lang';

  /// Arabic means «no translation», which is the app's own reading.
  static const String none = 'ar';

  /// The editions in the order the picker shows them.
  static const List<String> isos = <String>[
    'en', 'fr', 'ur', 'id', 'tr', 'de', 'es', 'nl', 'pt', 'fa',
  ];

  static const Map<String, String> asset = <String, String>{
    'en': 'assets/quran/translations/english.json',
    'fr': 'assets/quran/translations/french.json',
    'ur': 'assets/quran/translations/urdu.json',
    'id': 'assets/quran/translations/indonesian.json',
    'tr': 'assets/quran/translations/turkish.json',
    'de': 'assets/quran/translations/german.json',
    'es': 'assets/quran/translations/spanish.json',
    'nl': 'assets/quran/translations/dutch.json',
    'pt': 'assets/quran/translations/portuguese.json',
    'fa': 'assets/quran/translations/persian.json',
  };

  /// The name each language carries in its own tongue, so the picker needs no
  /// translation of its own.
  static const Map<String, String> nativeName = <String, String>{
    none: 'العربية',
    'en': 'English',
    'fr': 'Français',
    'ur': 'اردو',
    'id': 'Bahasa Indonesia',
    'tr': 'Türkçe',
    'de': 'Deutsch',
    'es': 'Español',
    'nl': 'Nederlands',
    'pt': 'Português',
    'fa': 'فارسی',
  };

  final Map<String, TranslationEdition> _loaded = <String, TranslationEdition>{};

  String _current = none;
  String get current => _current;
  bool get showing => _current != none;
  TranslationEdition? get edition => _loaded[_current];

  /// Reads the saved choice. Called once at startup.
  Future<void> loadSaved() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getString(prefsKey);
      if (v == null) return;
      if (v == none || asset.containsKey(v)) _current = v;
    } catch (_) {}
  }

  /// Chooses a language and remembers it. Loading is separate so the screen can
  /// show its own short indicator the first time a file is read.
  Future<void> pick(String iso) async {
    if (iso != none && !asset.containsKey(iso)) return;
    _current = iso;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(prefsKey, iso);
    } catch (_) {}
    if (iso != none) await ensure(iso);
  }

  /// Reads one edition into memory, once.
  Future<TranslationEdition?> ensure(String iso) async {
    final hit = _loaded[iso];
    if (hit != null) return hit;
    final path = asset[iso];
    if (path == null) return null;
    try {
      final raw = await rootBundle.loadString(path);
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final ed = TranslationEdition(
        meta: (m['meta'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{},
        ayahs: (m['ayahs'] as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{},
        info: (m['info'] as String?) ?? '',
      );
      _loaded[iso] = ed;
      return ed;
    } catch (_) {
      return null;
    }
  }

  /// The translation for one ayah in the chosen language, or null when the
  /// reading is Arabic or the ayah has none.
  String? ayah(String key) {
    if (_current == none) return null;
    return _loaded[_current]?.text(key);
  }

  List<String> notes(String key) {
    if (_current == none) return const <String>[];
    return _loaded[_current]?.notes(key) ?? const <String>[];
  }
}
