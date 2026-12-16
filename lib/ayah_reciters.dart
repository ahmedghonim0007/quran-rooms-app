/// The recitations that can be served one ayah at a time.
///
/// The mushaf's own reciter picker carries only these: an edition that cannot
/// be played ayah by ayah has no place on the reading page, and stays in the
/// audio library instead. One row per edition, labelled the way the library
/// labels it, so المنشاوي مرتل and المنشاوي تجويد are two rows and الحصري
/// carries three.
class AyahReciter {
  const AyahReciter(
    this.name,
    this.edition,
    this.folder, {
    this.country = '',
    this.photo,
  });

  /// The reciter, as the library spells him.
  final String name;

  /// The edition: مرتل، تجويد، معلم.
  final String edition;

  /// The folder at everyayah.com that holds his per-ayah files.
  final String folder;

  /// The country he is from, in Arabic, as a source states it. Empty when no
  /// source said so: a guess here would put the wrong flag beside his name.
  final String country;

  /// The key of his portrait in assets/reciters, or null when no openly
  /// licensed photograph of him could be found. The list then draws the gold
  /// portrait instead of a face, never a photograph lifted from another app.
  final String? photo;

  /// His portrait asset, when there is one.
  String? get photoAsset => photo == null ? null : 'assets/reciters/$photo.jpg';

  /// One ayah of one surah, zero-padded to three digits each.
  String url(int surah, int ayah) =>
      'https://everyayah.com/data/$folder/${surah.toString().padLeft(3, '0')}${ayah.toString().padLeft(3, '0')}.mp3';

  /// The name a bar or a list shows: «المنشاوي · تجويد».
  String get label => '$name · $edition';
}

/// Every edition that can be served per ayah, grouped by reciter in the order
/// the picker shows them. Each row was checked live on 2026-12-08 with four
/// ayahs (1:1, 2:255, 3:176, 114:6); two folders failed that check and are not
/// here: Ibrahim Akhdar (every ayah 404) and Mustafa Ismail (3:176 404).
const List<AyahReciter> kAyahReciters = <AyahReciter>[
AyahReciter('أحمد بن علي العجمي', 'مرتل', 'Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net', country: 'السعودية', photo: 'ajmi'),
  AyahReciter('أحمد نعينع', 'مرتل', 'Ahmed_Neana_128kbps', country: 'مصر', photo: 'naina'),
  AyahReciter('أكرم العلاقمي', 'مرتل', 'Akram_AlAlaqimy_128kbps'),
  AyahReciter('أيمن رشدي سويد', 'مرتل', 'Ayman_Sowaid_64kbps', country: 'سوريا', photo: 'sowaid'),
  AyahReciter('خالد القحطاني', 'مرتل', 'Khaalid_Abdullaah_al-Qahtaanee_192kbps'),
  AyahReciter('خليفة الطنيجي', 'مرتل', 'khalefa_al_tunaiji_64kbps'),
  AyahReciter('سعد الغامدي', 'مرتل', 'Ghamadi_40kbps', country: 'السعودية', photo: 'ghamdi'),
  AyahReciter('سعود الشريم', 'مرتل', 'Saood_ash-Shuraym_128kbps', country: 'السعودية', photo: 'shuraim'),
  AyahReciter('سهل ياسين', 'مرتل', 'Sahl_Yassin_128kbps', country: 'السعودية'),
  AyahReciter('شيخ أبو بكر الشاطري', 'مرتل', 'Abu_Bakr_Ash-Shaatree_128kbps', country: 'اليمن'),
  AyahReciter('صلاح البدير', 'مرتل', 'Salah_Al_Budair_128kbps', country: 'السعودية', photo: 'budair'),
  AyahReciter('عبدالباسط عبدالصمد', 'مرتل', 'Abdul_Basit_Murattal_192kbps', country: 'مصر', photo: 'basit'),
  AyahReciter('عبدالباسط عبدالصمد', 'تجويد', 'Abdul_Basit_Mujawwad_128kbps', country: 'مصر', photo: 'basit'),
  AyahReciter('عبدالرحمن السديس', 'مرتل', 'Abdurrahmaan_As-Sudais_192kbps', country: 'السعودية', photo: 'sudais'),
  AyahReciter('عبدالله المطرود', 'مرتل', 'Abdullah_Matroud_128kbps', country: 'السعودية', photo: 'matroud'),
  AyahReciter('عبدالله بصفر', 'مرتل', 'Abdullah_Basfar_192kbps', country: 'السعودية'),
  AyahReciter('عبدالله عواد الجهني', 'مرتل', 'Abdullaah_3awwaad_Al-Juhaynee_128kbps', country: 'السعودية', photo: 'juhany'),
  AyahReciter('عبدالمحسن القاسم', 'مرتل', 'Muhsin_Al_Qasim_192kbps', country: 'السعودية', photo: 'qasim'),
  AyahReciter('علي بن عبدالرحمن الحذيفي', 'مرتل', 'Hudhaify_128kbps', country: 'السعودية', photo: 'hudhaify'),
  AyahReciter('علي جابر', 'مرتل', 'Ali_Jaber_64kbps', country: 'السعودية', photo: 'alijaber'),
  AyahReciter('علي حجاج السويسي', 'مرتل', 'Ali_Hajjaj_AlSuesy_128kbps', country: 'مصر'),
  AyahReciter('فارس عباد', 'مرتل', 'Fares_Abbad_64kbps', country: 'اليمن'),
  AyahReciter('ماهر المعيقلي', 'مرتل', 'MaherAlMuaiqly128kbps', country: 'السعودية', photo: 'muaiqly'),
  AyahReciter('محمد أيوب', 'مرتل', 'Muhammad_Ayyoub_128kbps', country: 'السعودية'),
  AyahReciter('محمد الطبلاوي', 'مرتل', 'Mohammad_al_Tablaway_128kbps', country: 'مصر'),
  AyahReciter('محمد جبريل', 'مرتل', 'Muhammad_Jibreel_128kbps', country: 'مصر', photo: 'jibreel'),
  AyahReciter('محمد صديق المنشاوي', 'مرتل', 'Minshawy_Murattal_128kbps', country: 'مصر', photo: 'minshawi'),
  AyahReciter('محمد صديق المنشاوي', 'تجويد', 'Minshawy_Mujawwad_192kbps', country: 'مصر', photo: 'minshawi'),
  AyahReciter('محمد عبدالكريم', 'مرتل', 'Muhammad_AbdulKareem_128kbps'),
  AyahReciter('محمود خليل الحصري', 'مرتل', 'Husary_128kbps', country: 'مصر', photo: 'hussary'),
  AyahReciter('محمود خليل الحصري', 'تجويد', 'Husary_128kbps_Mujawwad', country: 'مصر', photo: 'hussary'),
  AyahReciter('محمود خليل الحصري', 'معلم', 'Husary_Muallim_128kbps', country: 'مصر', photo: 'hussary'),
  AyahReciter('محمود علي البنا', 'مرتل', 'mahmoud_ali_al_banna_32kbps', country: 'مصر', photo: 'banna'),
  AyahReciter('مشاري العفاسي', 'مرتل', 'Alafasy_128kbps', country: 'الكويت', photo: 'afasy'),
  AyahReciter('ناصر القطامي', 'مرتل', 'Nasser_Alqatami_128kbps', country: 'السعودية', photo: 'qatami'),
  AyahReciter('هاني الرفاعي', 'مرتل', 'Hani_Rifai_192kbps'),
  AyahReciter('ياسر الدوسري', 'مرتل', 'Yasser_Ad-Dussary_128kbps', country: 'السعودية', photo: 'dosari'),
  AyahReciter('ياسر سلامة', 'مرتل', 'Yaser_Salamah_128kbps'),
];
