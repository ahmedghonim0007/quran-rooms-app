/// The recitations that can be served one ayah at a time.
///
/// The mushaf's own reciter picker carries only these: an edition that cannot
/// be played ayah by ayah has no place on the reading page, and stays in the
/// audio library instead. One row per edition, labelled the way the library
/// labels it, so المنشاوي مرتل and المنشاوي تجويد are two rows and الحصري
/// carries three.
class AyahReciter {
  const AyahReciter(this.name, this.edition, this.folder);

  /// The reciter, as the library spells him.
  final String name;

  /// The edition: مرتل، تجويد، معلم.
  final String edition;

  /// The folder at everyayah.com that holds his per-ayah files.
  final String folder;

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
AyahReciter('أحمد بن علي العجمي', 'مرتل', 'Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net'),
  AyahReciter('أحمد نعينع', 'مرتل', 'Ahmed_Neana_128kbps'),
  AyahReciter('أكرم العلاقمي', 'مرتل', 'Akram_AlAlaqimy_128kbps'),
  AyahReciter('أيمن رشدي سويد', 'مرتل', 'Ayman_Sowaid_64kbps'),
  AyahReciter('خالد القحطاني', 'مرتل', 'Khaalid_Abdullaah_al-Qahtaanee_192kbps'),
  AyahReciter('خليفة الطنيجي', 'مرتل', 'khalefa_al_tunaiji_64kbps'),
  AyahReciter('سعد الغامدي', 'مرتل', 'Ghamadi_40kbps'),
  AyahReciter('سعود الشريم', 'مرتل', 'Saood_ash-Shuraym_128kbps'),
  AyahReciter('سهل ياسين', 'مرتل', 'Sahl_Yassin_128kbps'),
  AyahReciter('شيخ أبو بكر الشاطري', 'مرتل', 'Abu_Bakr_Ash-Shaatree_128kbps'),
  AyahReciter('صلاح البدير', 'مرتل', 'Salah_Al_Budair_128kbps'),
  AyahReciter('عبدالباسط عبدالصمد', 'مرتل', 'Abdul_Basit_Murattal_192kbps'),
  AyahReciter('عبدالباسط عبدالصمد', 'تجويد', 'Abdul_Basit_Mujawwad_128kbps'),
  AyahReciter('عبدالرحمن السديس', 'مرتل', 'Abdurrahmaan_As-Sudais_192kbps'),
  AyahReciter('عبدالله المطرود', 'مرتل', 'Abdullah_Matroud_128kbps'),
  AyahReciter('عبدالله بصفر', 'مرتل', 'Abdullah_Basfar_192kbps'),
  AyahReciter('عبدالله عواد الجهني', 'مرتل', 'Abdullaah_3awwaad_Al-Juhaynee_128kbps'),
  AyahReciter('عبدالمحسن القاسم', 'مرتل', 'Muhsin_Al_Qasim_192kbps'),
  AyahReciter('علي بن عبدالرحمن الحذيفي', 'مرتل', 'Hudhaify_128kbps'),
  AyahReciter('علي جابر', 'مرتل', 'Ali_Jaber_64kbps'),
  AyahReciter('علي حجاج السويسي', 'مرتل', 'Ali_Hajjaj_AlSuesy_128kbps'),
  AyahReciter('فارس عباد', 'مرتل', 'Fares_Abbad_64kbps'),
  AyahReciter('ماهر المعيقلي', 'مرتل', 'MaherAlMuaiqly128kbps'),
  AyahReciter('محمد أيوب', 'مرتل', 'Muhammad_Ayyoub_128kbps'),
  AyahReciter('محمد الطبلاوي', 'مرتل', 'Mohammad_al_Tablaway_128kbps'),
  AyahReciter('محمد جبريل', 'مرتل', 'Muhammad_Jibreel_128kbps'),
  AyahReciter('محمد صديق المنشاوي', 'مرتل', 'Minshawy_Murattal_128kbps'),
  AyahReciter('محمد صديق المنشاوي', 'تجويد', 'Minshawy_Mujawwad_192kbps'),
  AyahReciter('محمد عبدالكريم', 'مرتل', 'Muhammad_AbdulKareem_128kbps'),
  AyahReciter('محمود خليل الحصري', 'مرتل', 'Husary_128kbps'),
  AyahReciter('محمود خليل الحصري', 'تجويد', 'Husary_128kbps_Mujawwad'),
  AyahReciter('محمود خليل الحصري', 'معلم', 'Husary_Muallim_128kbps'),
  AyahReciter('محمود علي البنا', 'مرتل', 'mahmoud_ali_al_banna_32kbps'),
  AyahReciter('مشاري العفاسي', 'مرتل', 'Alafasy_128kbps'),
  AyahReciter('ناصر القطامي', 'مرتل', 'Nasser_Alqatami_128kbps'),
  AyahReciter('هاني الرفاعي', 'مرتل', 'Hani_Rifai_192kbps'),
  AyahReciter('ياسر الدوسري', 'مرتل', 'Yasser_Ad-Dussary_128kbps'),
  AyahReciter('ياسر سلامة', 'مرتل', 'Yaser_Salamah_128kbps'),
];


/// The editions the stories picker offers: the nine Ahmed named, in his order.
/// The rest of the library stays in the app (the mushaf and the player use it),
/// just not in this sheet, so a name he wants later is one line away.
AyahReciter _picker(String folder) => kAyahReciters.firstWhere((r) => r.folder == folder);

final List<AyahReciter> kPickerReciters = <AyahReciter>[
  _picker('Minshawy_Murattal_128kbps'),
  _picker('Husary_128kbps'),
  _picker('mahmoud_ali_al_banna_32kbps'),
  _picker('Abdul_Basit_Murattal_192kbps'),
  _picker('MaherAlMuaiqly128kbps'),
  _picker('Ghamadi_40kbps'),
  _picker('Alafasy_128kbps'),
  _picker('Nasser_Alqatami_128kbps'),
  _picker('Yasser_Ad-Dussary_128kbps'),
];
