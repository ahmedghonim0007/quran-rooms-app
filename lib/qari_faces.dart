/// Who each reciter is: the country he is from, and his portrait when we have
/// one we are allowed to use.
///
/// The catalogue the list is built from carries a name and the moshafs and
/// nothing else, so the country comes from here. It is filled only where the
/// person is known for certain: a wrong country under a sheikh's name is worse
/// than no country at all, and this table never guesses.
///
/// Photos are only ever one of two things: a picture of that person from a
/// source that licenses reuse, or a stylised portrait drawn here. Nothing is
/// taken from another app.
library;

/// One reciter's line: the country he is from, its flag, and his picture.
class QariFace {
  const QariFace({
    required this.country,
    required this.flag,
    this.photo,
  });

  /// The country in Arabic, as it is said: «مصر», «السعودية».
  final String country;

  /// The flag as the emoji, so no image is needed for it.
  final String flag;

  /// An asset path for a portrait we may use, or null for the stylised one.
  final String? photo;
}

/// Strips what Arabic names carry loosely, so «عبدالباسط عبد الصمد» and
/// «عبد الباسط عبدالصمد» land on the same entry.
String qariKey(String name) => name
    .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'[^\u0621-\u064A]'), '')
    .trim();

/// The reciters we can name a country for. Keyed by [qariKey].
const Map<String, QariFace> kQariFaces = <String, QariFace>{
  'محمود خليل الحصري': QariFace(country: 'مصر', flag: '🇪🇬'),
  'محمد رفعت': QariFace(country: 'مصر', flag: '🇪🇬'),
  'محمود علي البنا': QariFace(country: 'مصر', flag: '🇪🇬'),
  'عبد الباسط عبد الصمد': QariFace(country: 'مصر', flag: '🇪🇬'),
  'محمد صديق المنشاوي': QariFace(country: 'مصر', flag: '🇪🇬'),
  'مصطفى اسماعيل': QariFace(country: 'مصر', flag: '🇪🇬'),
  'احمد نعينع': QariFace(country: 'مصر', flag: '🇪🇬'),
  'محمد الطبلاوي': QariFace(country: 'مصر', flag: '🇪🇬'),
  'علي الحذيفي': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'عبد الرحمن السديس': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'ماهر المعيقلي': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'سعد الغامدي': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'ياسر الدوسري': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'احمد العجمي': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'عبد الله بصفر': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'محمد ايوب': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'خالد الجليل': QariFace(country: 'السعودية', flag: '🇸🇦'),
  'مشاري العفاسي': QariFace(country: 'الكويت', flag: '🇰🇼'),
};

/// What we know about a reciter by name, or null when we know nothing for
/// certain.
QariFace? qariFace(String name) => kQariFaces[qariKey(name)];
