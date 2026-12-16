/// The prints of the mushaf the app can show, and where each one's pages come
/// from.
///
/// Every print here is one of the King Fahd Complex's own digital mushafs,
/// which the Complex publishes as free digital copies for use in software. The
/// five vector sets are the Complex's *Digital Mushaf* master files, page by
/// page, published with their ayah polygons by the quran-svg project
/// (CC BY 4.0 for the polygon layer and the metadata, MIT for the tools; the
/// artwork itself is the Complex's). The Ḥafṣ print keeps the Complex's own
/// PNG pages that the app already reads.
library;

import 'package:shared_preferences/shared_preferences.dart';

/// One print: its Arabic name, what it is, and where its pages come from.
class MushafPrint {
  const MushafPrint({
    required this.key,
    required this.name,
    required this.note,
    this.edition,
  });

  /// Stable key, used for the saved choice and for the page files on the phone.
  final String key;

  /// The riwayah's name, as a reader says it.
  final String name;

  /// One line under the name: whose recitation and which print.
  final String note;

  /// The edition folder on the vector CDN, or null for the Madinah PNG pages.
  final String? edition;

  bool get vector => edition != null;
}

/// The prints on offer. Ḥafṣ is the one the app has always shown; the rest are
/// the Complex's other riwayat, each its own printed page.
const List<MushafPrint> kMushafPrints = <MushafPrint>[
  MushafPrint(
    key: 'hafs',
    name: 'حفص',
    note: 'مصحف المدينة — حفص عن عاصم',
  ),
  MushafPrint(
    key: 'warsh',
    name: 'ورش',
    note: 'مصحف المدينة — ورش عن نافع',
    edition: 'warsh-kfqc',
  ),
  MushafPrint(
    key: 'qalon',
    name: 'قالون',
    note: 'مصحف المدينة — قالون عن نافع',
    edition: 'qalon-kfqc',
  ),
  MushafPrint(
    key: 'douri',
    name: 'الدوري',
    note: 'مصحف المدينة — الدوري عن أبي عمرو',
    edition: 'douri-kfqc',
  ),
  MushafPrint(
    key: 'shubah',
    name: 'شعبة',
    note: 'مصحف المدينة — شعبة عن عاصم',
    edition: 'shubah-kfqc',
  ),
];

MushafPrint printByKey(String? key) => kMushafPrints.firstWhere(
      (p) => p.key == key,
      orElse: () => kMushafPrints.first,
    );

/// The page artwork for a vector print, one file per page, served from the
/// project's own immutable CDN.
const String kMushafSvgBase = 'https://cdn.quran.ws/svg/pages/v1.1.1';

String mushafSvgUrl(String edition, int page) =>
    '$kMushafSvgBase/$edition/${page.toString().padLeft(3, '0')}.svg';

/// The saved print, kept across launches.
const String kPrintPrefsKey = 'pm_print';

Future<MushafPrint> loadMushafPrint() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return printByKey(prefs.getString(kPrintPrefsKey));
  } catch (_) {
    // No saved choice, or no store to read it from: the Ḥafṣ print.
    return kMushafPrints.first;
  }
}

Future<void> saveMushafPrint(MushafPrint print) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kPrintPrefsKey, print.key);
  } catch (_) {}
}
