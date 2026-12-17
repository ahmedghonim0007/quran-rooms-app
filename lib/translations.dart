import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'i18n.dart' show gLang;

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

  /// Arabic means «no translation», which is the app's own reading.
  static const String none = 'ar';

  /// The editions in the order the picker shows them.
  static const List<String> isos = <String>[
    'en', 'fr', 'ur', 'id', 'tr', 'de', 'es', 'nl', 'pt', 'fa', 'ru', 'it',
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
    'ru': 'assets/quran/translations/russian.json',
    'it': 'assets/quran/translations/italian.json',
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
    'ru': 'Русский',
    'it': 'Italiano',
  };

  /// The app language is the only thing that picks the translation: every
  /// language that has an edition here follows it, and the two codes that are
  /// not one to one are written out, so nothing has to be guessed.
  static const Map<String, String> appToEdition = <String, String>{
    'en': 'en',
    'fr': 'fr',
    'ur': 'ur',
    'id': 'id',
    'tr': 'tr',
    'de': 'de',
    'es': 'es',
    'nl': 'nl',
    'pt': 'pt',
    'pt_BR': 'pt',
    'pt_PT': 'pt',
    'fa': 'fa',
    'ru': 'ru',
    'it': 'it',
  };

  /// The edition that belongs to a language of the app, or [none] when the
  /// language has no published translation inside the app.
  static String isoFor(String appLang) => appToEdition[appLang] ?? none;

  final Map<String, TranslationEdition> _loaded = <String, TranslationEdition>{};

  /// The edition of the language the app is in right now.
  String get current => isoFor(gLang);
  bool get showing => current != none;
  TranslationEdition? get edition => _loaded[current];

  /// The edition of any language that has one, loaded or not.
  TranslationEdition? editionOf(String iso) => _loaded[iso];

  /// Reads the edition of the current app language into memory, once. Nothing
  /// is read while the app is in Arabic: Arabic is the reading itself.
  Future<TranslationEdition?> ensureCurrent() async => ensure(current);

  /// Reads one edition into memory, once.
  Future<TranslationEdition?> ensure(String iso) async {
    if (iso == none) return null;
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
  String? ayah(String key) => _loaded[current]?.text(key);

  List<String> notes(String key) => _loaded[current]?.notes(key) ?? const <String>[];
}
