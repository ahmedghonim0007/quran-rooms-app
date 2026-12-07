const List<String> kSurahs = [
  'الفاتحة', 'البقرة', 'آل عمران', 'النساء', 'المائدة', 'الأنعام', 'الأعراف', 'الأنفال', 'التوبة', 'يونس',
  'هود', 'يوسف', 'الرعد', 'إبراهيم', 'الحجر', 'النحل', 'الإسراء', 'الكهف', 'مريم', 'طه',
  'الأنبياء', 'الحج', 'المؤمنون', 'النور', 'الفرقان', 'الشعراء', 'النمل', 'القصص', 'العنكبوت', 'الروم',
  'لقمان', 'السجدة', 'الأحزاب', 'سبأ', 'فاطر', 'يس', 'الصافات', 'ص', 'الزمر', 'غافر',
  'فصلت', 'الشورى', 'الزخرف', 'الدخان', 'الجاثية', 'الأحقاف', 'محمد', 'الفتح', 'الحجرات', 'ق',
  'الذاريات', 'الطور', 'النجم', 'القمر', 'الرحمن', 'الواقعة', 'الحديد', 'المجادلة', 'الحشر', 'الممتحنة',
  'الصف', 'الجمعة', 'المنافقون', 'التغابن', 'الطلاق', 'التحريم', 'الملك', 'القلم', 'الحاقة', 'المعارج',
  'نوح', 'الجن', 'المزمل', 'المدثر', 'القيامة', 'الإنسان', 'المرسلات', 'النبأ', 'النازعات', 'عبس',
  'التكوير', 'الانفطار', 'المطففين', 'الانشقاق', 'البروج', 'الطارق', 'الأعلى', 'الغاشية', 'الفجر', 'البلد',
  'الشمس', 'الليل', 'الضحى', 'الشرح', 'التين', 'العلق', 'القدر', 'البينة', 'الزلزلة', 'العاديات',
  'القارعة', 'التكاثر', 'العصر', 'الهمزة', 'الفيل', 'قريش', 'الماعون', 'الكوثر', 'الكافرون', 'النصر',
  'المسد', 'الإخلاص', 'الفلق', 'الناس',
];

/// A single playable item: a surah recitation, an adhan, ...
const String kAudioUA = 'QuranRooms/1.0.3 (Android; +https://github.com/ahmedghonim0007/apps)';

class Track {
  const Track(this.url, this.title, this.sub);
  final String url, title, sub;
}


class Muezzin {
  const Muezzin(this.name, this.sub, this.itemUrl, this.tracks);
  final String name, sub, itemUrl;
  final List<Track> tracks;
}

/// Adhan recordings grouped by muezzin. Sources: Wikimedia Commons and the
/// Internet Archive. [itemUrl] is the attribution kept for الإعدادات ← عن التطبيق.
const List<Muezzin> kMuezzinin = [
  Muezzin('مصطفى إسماعيل', '', 'https://archive.org/details/Mustafa_Azan', [
    Track('https://archive.org/download/Mustafa_Azan/01-Azan_Royalpalace_1948.mp3', 'أذان القصر الملكي ١٩٤٨', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/02-Azan_Syria_1957%20%28Hojorat.Qaf%29.mp3', 'أذان سوريا ١٩٥٧', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/03-Azan_Syria_1957%20%28Qaf.Zariat.Qesar%29.mp3', 'أذان سوريا ١٩٥٧ · قاف', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/04-Azan_Syria_1958%20%28Forqan.Haqqah%29.mp3', 'أذان سوريا ١٩٥٨', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/05-Azan_AlAzhar_1960%20%28Fajr.Balad.Shams%29.mp3', 'أذان الفجر · الأزهر ١٩٦٠', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/06-Azan_Alexandria_1964%20%28Kahf.Naziat%29.mp3', 'أذان الإسكندرية ١٩٦٤', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/07-Azan_Iraq_1967%20%28Kahf.Alaq%29.mp3', 'أذان العراق ١٩٦٧', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/08-Azan_Tanta_1967%20%28Kahf%29.mp3', 'أذان طنطا ١٩٦٧', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/09-Azan_Turkia_1969%20%28Qesar%29.mp3', 'أذان تركيا ١٩٦٩', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/10-Azan_Turkia_1969%20%28Qaf.Haqqah%29.mp3', 'أذان تركيا ١٩٦٩ · قاف', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/11-Azan_AlAzhar_70s%20%28Kahf%29.mp3', 'أذان الأزهر · السبعينات', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/12-Azan_AlAzhar_70s%20%28Qamar.Alrahman%29.mp3', 'أذان الأزهر · السبعينات ٢', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/13-Azan_Cairo_70s%20%28Furqan.Qesar%29.mp3', 'أذان القاهرة · السبعينات', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/14-Azan_MitGazal_70s%20%28Ghashiah.Qesar%29.mp3', 'أذان ميت غزال · السبعينات', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/15-Azan_Armant_1971%20%28Ghashiah.Qesar%29.mp3', 'أذان أرمنت ١٩٧١', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/16-Azan_Beirut_1974%20%28Kahf.Kauthar%29.mp3', 'أذان بيروت ١٩٧٤', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/17-Azan_Demyat_1978%20%28Kahf%29.mp3', 'أذان دمياط ١٩٧٨', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/18-Azan%20%28AleEmran.Taregh%29.mp3', 'أذان · آل عمران', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/19-Azan_Studio.mp3', 'أذان من الاستوديو ١', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/Mustafa_Azan/20-Azan_Studio.mp3', 'أذان من الاستوديو ٢', 'مصطفى إسماعيل'),
    Track('https://archive.org/download/20231226_20231226_1744/%D8%A7%D8%B0%D8%A7%D9%86%20%D9%86%D8%A7%D8%AF%D8%B1%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%85%D8%B5%D8%B7%D9%81%D9%8A%20%D8%A7%D8%B3%D9%85%D8%A7%D8%B9%D9%8A%D9%84%20%20%D9%85%D8%AA%D8%B9%D9%87%20%D9%84%D8%A7%D9%86%D9%87%D8%A7%D8%A6%D9%8A%D9%87%20%D9%81%D9%8A%20%D8%B0%D9%83%D8%B1%D8%A7%D9%87%20.mp3', 'أذان نادر', 'مصطفى إسماعيل'),
  ]),
  Muezzin('عبدالمجيد السريحي', 'مسجد قباء', 'https://archive.org/details/skl385_hotmail', [
    Track('https://archive.org/download/skl385_hotmail/%D9%85%D8%A4%D8%B0%D9%86%20%D9%82%D8%A8%D8%A7%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D9%85%D8%AC%D9%8A%D8%AF%20%D8%A7%D9%84%D8%B3%D8%B1%D9%8A%D8%AD%D9%8A.mp3', 'أذان مسجد قباء', 'عبدالمجيد السريحي'),
    Track('https://archive.org/download/zied_hadj_hassen1/%D8%A7%D9%84%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B9%D8%B0%D8%A8%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D9%85%D8%AC%D9%8A%D8%AF%20%D8%A7%D9%84%D8%B3%D8%B1%D9%8A%D8%AD%D9%8A%20%20%D9%85%D8%A4%D8%B0%D9%86%20%D9%85%D8%B3%D8%AC%D8%AF%20%D9%82%D8%A8%D8%A7%D8%A1.mp3', 'أذان عذب', 'عبدالمجيد السريحي'),
    Track('https://archive.org/download/304143641436/%D8%A7%D8%B0%D8%A7%D9%86%20%D8%B9%D8%B4%D8%A7%D8%A1%2030-4-1436%20%D8%A7%D9%84%D8%B3%D8%B1%D9%8A%D8%AD%D9%8A.mp3', 'أذان العشاء', 'عبدالمجيد السريحي'),
    Track('https://archive.org/download/123143631436/%D8%A7%D8%B0%D8%A7%D9%86%20%D9%85%D8%BA%D8%B1%D8%A8%2012-3-1436%20%D8%A7%D9%84%D8%B3%D8%B1%D9%8A%D8%AD%D9%8A.mp3', 'أذان المغرب', 'عبدالمجيد السريحي'),
  ]),
  Muezzin('حمد دغريري', '', 'https://archive.org/details/x-2-download.app-10-1445-128-kbps', [
    Track('https://archive.org/download/x-2-download.app-10-1445-128-kbps/X2Download.app%20-%20%D8%A3%D8%B0%D8%A7%D9%86%20%D9%85%D8%AF%D9%86%D9%8A%20%D8%B1%D9%87%D9%8A%D8%A8%20%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D8%AD%D9%85%D8%AF%20%D8%AF%D8%BA%D8%B1%D9%8A%D8%B1%D9%8A%20-%20%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D9%81%D8%AC%D8%B1%20%D8%A7%D9%84%D8%A3%D9%88%D9%84%20%D8%A7%D9%84%D9%8A%D9%88%D9%85%20%D8%A7%D9%84%D8%A3%D8%B1%D8%A8%D8%B9%D8%A7%D8%A1%2010%20%D8%B1%D8%A8%D9%8A%D8%B9%20%D8%A7%D9%84%D8%A2%D8%AE%D8%B1%201445%D9%87%D9%80%20%28128%20kbps%29.mp3', 'أذان الفجر الأول', 'حمد دغريري'),
    Track('https://archive.org/download/y-2mate.com-1-1445_20230719_2216/y2mate.com%20-%20%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B8%D9%87%D8%B1%20%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D8%AD%D9%85%D8%AF%20%D8%AF%D8%BA%D8%B1%D9%8A%D8%B1%D9%8A%20%D8%A7%D9%84%D8%A3%D8%B1%D8%A8%D8%B9%D8%A7%D8%A1%201%20%D9%85%D8%AD%D8%B1%D9%85%201445%D9%87%D9%80.mp3', 'أذان الظهر', 'حمد دغريري'),
    Track('https://archive.org/download/SheikhDughreereeDuhurAdhan17thSeptember2013/SheikhDughreereeDuhurAdhan17thSeptember2013.mp3', 'أذان الظهر', 'حمد دغريري'),
  ]),
  Muezzin('نايف فيده', 'الحرم المكي', 'https://archive.org/details/SheikhNayif23rdJuly10FajerAdhan_68', [
    Track('https://archive.org/download/SheikhNayif23rdJuly10FajerAdhan_68/SheikhNayif23rdJuly10FajerAdhan.mp3', 'أذان الفجر', 'نايف فيده'),
    Track('https://archive.org/download/SheikhNaifTahajjudAdhan4thMarch2009/4thMARCH2009.mp3', 'أذان التهجد', 'نايف فيده'),
    Track('https://archive.org/download/3913MakkahIshaAdhanSheikhNayf/3-9-13%20Makkah%20Isha%20Adhan%20Sheikh%20Nayf.mp3', 'أذان العشاء بمكة', 'نايف فيده'),
  ]),
  Muezzin('حسان رشاد زبيدي', 'الحرم المكي', 'https://archive.org/details/athan-makkah-1426h.rm', [
    Track('https://archive.org/download/athan-makkah-1426h.rm/athan-makkah-1426h.rm.mp3', 'أذان الحرم المكي ١٤٢٦هـ', 'حسان رشاد زبيدي'),
    Track('https://archive.org/download/20230126_20230126_0400/015-hsan-zabad__up_by_muslem.mp3', 'أذان الحرم المكي', 'حسان رشاد زبيدي'),
  ]),
  Muezzin('فاروق حضراوي', 'الحرم المكي', 'https://archive.org/details/athan2_202301', [
    Track('https://archive.org/download/athan2_202301/athan2.mp3', 'أذان الحرم المكي', 'فاروق حضراوي'),
    Track('https://archive.org/download/SheikhFarooqHadhrawi24thJuly10FajerAdhan/SheikhFarooqHadhrawi24thJuly10FajerAdhan.mp3', 'أذان الفجر', 'فاروق حضراوي'),
  ]),
  Muezzin('فيصل نعمان', '', 'https://archive.org/details/22-1444_202307', [
    Track('https://archive.org/download/22-1444_202307/My%20Audio.mp3', 'أذان العشاء', 'فيصل نعمان'),
    Track('https://archive.org/download/y-2mate.com-2-1445_20230721_1908/y2mate.com%20-%20%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D9%85%D8%BA%D8%B1%D8%A8%20%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D9%81%D9%8A%D8%B5%D9%84%20%D9%86%D8%B9%D9%85%D8%A7%D9%86%20%D8%A7%D9%84%D8%AE%D9%85%D9%8A%D8%B3%202%20%D9%85%D8%AD%D8%B1%D9%85%201445%D9%87%D9%80.mp3', 'أذان المغرب', 'فيصل نعمان'),
  ]),
  Muezzin('محمد خليل رمل', 'الحرم المكي', 'https://archive.org/details/4004_20230126', [
    Track('https://archive.org/download/4004_20230126/4004.mp3', 'أذان الحرم المكي', 'محمد خليل رمل'),
    Track('https://archive.org/download/AdhanImitatingSheikh/SheikhMuhammadKhaleelRaml.mp3', 'أذان', 'محمد خليل رمل'),
  ]),
  Muezzin('محمد صديق المنشاوي', '', 'https://archive.org/details/20230209_20230209_1744', [
    Track('https://archive.org/download/20230209_20230209_1744/%D8%A7%D8%B0%D8%A7%D9%86%20%D9%86%D8%A7%D8%AF%D8%B1%20%D8%AC%D8%AF%D8%A7%20%D8%AA%D8%AE%D8%B4%D8%B9%20%D9%84%D9%87%20%D8%A7%D9%84%D9%82%D9%84%D9%88%D8%A8%20%D8%A8%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%85%D8%AD%D9%85%D8%AF%20%D8%B5%D8%AF%D9%8A%D9%82%20%D8%A7%D9%84%D9%85%D9%86%D8%B4%D8%A7%D9%88%D9%8A%20%D9%85%D9%86%20%D9%81%D8%AA%D8%B1%D8%A9%20%D8%A7%D9%84%D8%AE%D9%85%D8%B3%D9%8A%D9%86%D8%A7%D8%AA.mp3', 'أذان من الخمسينات', 'محمد صديق المنشاوي'),
    Track('https://archive.org/download/Athanlelmenshawy/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%85%D8%AD%D9%85%D8%AF%20%D8%B5%D8%AF%D9%8A%D9%82%20%D8%A7%D9%84%D9%85%D9%86%D8%B4%D8%A7%D9%88%D9%8A.mp3', 'أذان من المسجد الأموي بدمشق', 'محمد صديق المنشاوي'),
  ]),
  Muezzin('نصر الدين طوبار', 'مصر', 'https://archive.org/details/20260507_20260507_0101', [
    Track('https://archive.org/download/20260507_20260507_0101/%D8%A2%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D9%81%D8%AC%D8%B1%20%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1.mp3', 'أذان الفجر', 'نصر الدين طوبار'),
    Track('https://archive.org/download/20210125_20210125_1047/%D8%A7%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D9%81%D8%AC%D8%B1%20%D9%84%D9%81%D8%B6%D9%8A%D9%84%D8%A9%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D8%B1%D8%AD%D9%85%D8%A9%20%D8%A7%D9%84%D9%84%D9%87.mp3', 'أذان الفجر', 'نصر الدين طوبار'),
  ]),
  Muezzin('أحمد خوجة', 'الحرم المكي', 'https://archive.org/details/AlharamAlmakki_20150403', [
    Track('https://archive.org/download/AlharamAlmakki_20150403/AdhanAhmadKhoja.mp3', 'أذان', 'أحمد خوجة'),
  ]),
  Muezzin('أحمد عفيفي', '', 'https://archive.org/details/y-2mate.com-1-1445_20230719_2232', [
    Track('https://archive.org/download/y-2mate.com-1-1445_20230719_2232/y2mate.com%20-%20%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B8%D9%87%D8%B1%20%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D8%A3%D8%AD%D9%85%D8%AF%20%D8%B9%D9%81%D9%8A%D9%81%D9%8A%20%D8%A7%D9%84%D8%A3%D8%B1%D8%A8%D8%B9%D8%A7%D8%A1%201%20%D9%85%D8%AD%D8%B1%D9%85%201445%D9%87%D9%80.mp3', 'أذان الظهر', 'أحمد عفيفي'),
  ]),
  Muezzin('إبراهيم المدني', '', 'https://archive.org/details/14-1446', [
    Track('https://archive.org/download/14-1446/%D8%A3%D8%B0%D8%A7%D9%86_%D8%A7%D9%84%D9%85%D8%BA%D8%B1%D8%A8_%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86_%D8%A5%D8%A8%D8%B1%D8%A7%D9%87%D9%8A%D9%85_%D8%A7%D9%84%D9%85%D8%AF%D9%86%D9%8A_%D8%A7%D9%84%D8%A3%D8%AD%D8%AF_14_%D8%B5%D9%81%D8%B1_1446%D9%87%D9%80.m4a', 'أذان المغرب', 'إبراهيم المدني'),
  ]),
  Muezzin('إبراهيم جاويش', '', 'https://archive.org/details/mohammed_motawa2001_yahoo_2_201410', [
    Track('https://archive.org/download/mohammed_motawa2001_yahoo_2_201410/%D8%A7%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%A7%D8%A8%D8%B1%D8%A7%D9%87%D9%8A%D9%85%20%D8%AC%D8%A7%D9%88%D9%8A%D8%B42.mp3', 'أذان', 'إبراهيم جاويش'),
  ]),
  Muezzin('السيد عبد الرحمن', 'مصر', 'https://archive.org/details/alhafiz331_hotmail_13', [
    Track('https://archive.org/download/alhafiz331_hotmail_13/13.MP3', 'أذان', 'السيد عبد الرحمن'),
  ]),
  Muezzin('حسن بن أحمد شحات', '', 'https://archive.org/details/mecca_202306', [
    Track('https://archive.org/download/mecca_202306/mecca.mp3', 'أذان', 'حسن بن أحمد شحات'),
  ]),
  Muezzin('حسن خاشقجي', '', 'https://archive.org/details/15-1446_20240909', [
    Track('https://archive.org/download/15-1446_20240909/%D8%A3%D8%B0%D8%A7%D9%86_%D8%A7%D9%84%D8%B9%D8%B5%D8%B1_%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86_%D8%AD%D8%B3%D9%86_%D8%AE%D8%A7%D8%B4%D9%82%D8%AC%D9%8A_%D8%A7%D9%84%D8%A7%D8%AB%D9%86%D9%8A%D9%86_15_%D8%B5%D9%81%D8%B1_1446%D9%87%D9%80.m4a', 'أذان العصر', 'حسن خاشقجي'),
  ]),
  Muezzin('رامي الجمل', '', 'https://archive.org/details/yamani_tv_qraan_yahoo_20150320', [
    Track('https://archive.org/download/yamani_tv_qraan_yahoo_20150320/%D8%A7%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%AC%D9%85%D8%B9%D8%A9%20%20%D8%A8%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B1%D8%A7%D9%85%D9%89%20%D8%A7%D9%84%D8%AC%D9%85%D9%84.mp3', 'أذان الجمعة', 'رامي الجمل'),
  ]),
  Muezzin('سعيد الجندي', '', 'https://archive.org/details/anaskhaled96_yahoo_20151209', [
    Track('https://archive.org/download/anaskhaled96_yahoo_20151209/%D8%A7%D8%B0%D8%A7%D9%86%20%20%D8%B1%D8%A7%D8%A6%D8%B9%20%D8%A8%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D8%B9%D9%8A%D8%AF%20%D8%A7%D9%84%D8%AC%D9%86%D8%AF%D9%8A.mp3', 'أذان', 'سعيد الجندي'),
  ]),
  Muezzin('سيد عبدالحي', '', 'https://archive.org/details/bokharisayed_gmail_20140228', [
    Track('https://archive.org/download/bokharisayed_gmail_20140228/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%B3%D9%8A%D8%AF%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D8%AD%D9%8A%20-%D8%AC%D8%A7%D9%85%D8%B9%20%D8%A7%D9%84%D8%B7%D9%8A%D8%A7%D8%B1.mp3', 'أذان', 'سيد عبدالحي'),
  ]),
  Muezzin('شعبان الصياد', 'مصر', 'https://archive.org/details/mp-3-160-k_202601', [
    Track('https://archive.org/download/mp-3-160-k_202601/%D8%A7%D8%B1%D9%88%D8%B9%20%D8%A7%D8%B0%D8%A7%D9%86%20%D9%84%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B4%D8%B9%D8%A8%D8%A7%D9%86%20%D8%A7%D9%84%D8%B5%D9%8A%D8%A7%D8%AF%20%E2%9C%A8%E2%9C%A8%28MP3_160K%29.mp3', 'أذان', 'شعبان الصياد'),
  ]),
  Muezzin('عادل كاتب', '', 'https://archive.org/details/y-2mate.com-1-1445_20230719_2241', [
    Track('https://archive.org/download/y-2mate.com-1-1445_20230719_2241/y2mate.com%20-%20%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D9%85%D8%BA%D8%B1%D8%A8%20%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D8%B9%D8%A7%D8%AF%D9%84%20%D9%83%D8%A7%D8%AA%D8%A8%20%D8%A7%D9%84%D8%A3%D8%B1%D8%A8%D8%B9%D8%A7%D8%A1%201%20%D9%85%D8%AD%D8%B1%D9%85%201445%D9%87%D9%80.mp3', 'أذان المغرب', 'عادل كاتب'),
  ]),
  Muezzin('عبد الله الجزائري', '', 'https://archive.org/details/rachid_samir_yahoo', [
    Track('https://archive.org/download/rachid_samir_yahoo/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B8%D9%87%D8%B1%20%D9%84%D9%84%D9%82%D8%A7%D8%B1%D8%A6%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D9%84%D9%87%20%D8%A7%D9%84%D8%AC%D8%B2%D8%A7%D8%A6%D8%B1%D9%8A%20%D8%A8%D9%85%D8%B3%D8%AC%D8%AF%20%D9%82%D8%B1%D9%8A%D8%A9%20%D8%A2%D9%8A%D8%AA%20%D8%B9%D9%84%D9%88%D8%A7%D9%86.mp3', 'أذان الظهر', 'عبد الله الجزائري'),
  ]),
  Muezzin('عبد الله ريس', 'الحرم المكي', 'https://archive.org/details/adhan-makka-manayer', [
    Track('https://archive.org/download/adhan-makka-manayer/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D9%85%D8%BA%D8%B1%D8%A8%20%D9%85%D9%86%20%D8%A7%D9%84%D8%AD%D8%B1%D9%85%20%D8%A7%D9%84%D9%85%D9%83%D9%8A%20-%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D9%84%D9%87%20%D8%B1%D9%8A%D8%B3%20%D9%88%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%A4%D8%B0%D9%86.mp3', 'أذان المغرب من الحرم المكي', 'عبد الله ريس'),
  ]),
  Muezzin('عبد الناصر حرك', '', 'https://archive.org/details/adhan-from-egypt-abdulnasser-harak', [
    Track('https://archive.org/download/adhan-from-egypt-abdulnasser-harak/Adhan%20from%20Egypt%20Abdulnasser%20Harak.mp3', 'أذان من مصر', 'عبد الناصر حرك'),
  ]),
  Muezzin('عبدالغني عبدالله سرحان', '', 'https://archive.org/details/AzanShekhAbdelGhanySrhan', [
    Track('https://archive.org/download/AzanShekhAbdelGhanySrhan/AzanShekhAbdelGhanySrhan.mp3', 'أذان الفجر', 'عبدالغني عبدالله سرحان'),
  ]),
  Muezzin('عبدالله الغريري', '', 'https://archive.org/details/abdullah-alghoriri-shaqra', [
    Track('https://archive.org/download/abdullah-alghoriri-shaqra/abdullah-alghoriri-shaqra.mp3', 'أذان', 'عبدالله الغريري'),
  ]),
  Muezzin('عبدالله باعفيف', '', 'https://archive.org/details/y-2mate.com-1-1445_20230719_2247', [
    Track('https://archive.org/download/y-2mate.com-1-1445_20230719_2247/y2mate.com%20-%20%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B9%D8%B4%D8%A7%D8%A1%20%D9%84%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D9%84%D9%87%20%D8%A8%D8%A7%D8%B9%D9%81%D9%8A%D9%81%20%D8%A7%D9%84%D8%A3%D8%B1%D8%A8%D8%B9%D8%A7%D8%A1%201%20%D9%85%D8%AD%D8%B1%D9%85%201445%D9%87%D9%80.mp3', 'أذان العشاء', 'عبدالله باعفيف'),
  ]),
  Muezzin('عدلان', '', 'https://archive.org/details/20200117_20200117_0734', [
    Track('https://archive.org/download/20200117_20200117_0734/%D8%A3%D8%B0%D8%A7%D9%86_%D8%B9%D8%AF%D9%84%D8%A7%D9%86.mp3', 'أذان', 'عدلان'),
  ]),
  Muezzin('علي البراق', '', 'https://archive.org/details/20250204_20250204_2309', [
    Track('https://archive.org/download/20250204_20250204_2309/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%B1%D8%A7%D8%A6%D8%B9%20%D9%84%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D9%84%D9%8A%20%D8%A7%D9%84%D8%A8%D8%B1%D8%A7%D9%82%20%D8%A7%D9%84%D9%82%D9%8A%D8%B1%D9%88%D8%A7%D9%86%D9%8A%20%D8%A7%D9%84%D8%AA%D9%88%D9%86%D8%B3%D9%8A.mp3', 'أذان', 'علي البراق'),
  ]),
  Muezzin('علي محمود', 'مصر', 'https://archive.org/details/hanyelbaik1971_hotmail_201307', [
    Track('https://archive.org/download/hanyelbaik1971_hotmail_201307/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D9%84%D9%8A%20%D9%85%D8%AD%D9%85%D9%88%D8%AF.mp3', 'أذان', 'علي محمود'),
  ]),
  Muezzin('عمر سنبل', '', 'https://archive.org/details/23114361146', [
    Track('https://archive.org/download/23114361146/%D8%A7%D8%B0%D8%A7%D9%86%20%D8%B9%D8%B4%D8%A7%D8%A1%2023-1-1436%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D9%85%D8%B1%20%D8%B3%D9%86%D8%A8%D9%84.mp3', 'أذان العشاء', 'عمر سنبل'),
  ]),
  Muezzin('فيصل الفارسي', '', 'https://archive.org/details/22222222222222224firdwsiy1433_gmail_201712', [
    Track('https://archive.org/download/22222222222222224firdwsiy1433_gmail_201712/.%D8%A3%D8%B0%D8%A7%D9%86%20%D8%B5%D9%84%D8%A7%D8%A9%20%D8%A7%D9%84%D8%B9%D8%B4%D8%A7%D8%A1%20%D8%A8%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D9%81%D9%8A%D8%B5%D9%84%20%D8%A7%D9%84%D9%81%D8%A7%D8%B1%D8%B3%D9%8A.mp3', 'أذان العشاء', 'فيصل الفارسي'),
  ]),
  Muezzin('محمد حكيم', '', 'https://archive.org/details/10314363136', [
    Track('https://archive.org/download/10314363136/%D8%A7%D8%B0%D8%A7%D9%86%20%D8%B9%D8%B4%D8%A7%D8%A1%2010-3-1436%20%D9%85%D8%AD%D9%85%D8%AF%20%D8%AD%D9%83%D9%8A%D9%85.mp3', 'أذان العشاء', 'محمد حكيم'),
  ]),
  Muezzin('محمد سراج معروف', '', 'https://archive.org/details/3525555555555555555555555555555555746', [
    Track('https://archive.org/download/3525555555555555555555555555555555746/.%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%AC%D9%85%D8%B9%D8%A9%20%D8%A7%D9%84%D8%AB%D8%A7%D9%86%D9%8A%20-%20%D8%A7%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D9%85%D8%AD%D9%85%D8%AF%20%D8%B3%D8%B1%D8%A7%D8%AC%20%D9%85%D8%B9%D8%B1%D9%88%D9%81%20-%20%D8%B1%D8%AD%D9%85%D9%87%20%D8%A7%D9%84%D9%84%D9%87%20-%2017%20%D9%85%D8%AD%D8%B1%D9%85%201437%20%D9%85%D9%86%20%D8%A7%D9%84%D8%AD%D8%B1%D9%85%20%D8%A7%D9%84%D9%85%D9%83%D9%8A.mp3', 'أذان الجمعة', 'محمد سراج معروف'),
  ]),
  Muezzin('محمد غراب', '', 'https://archive.org/details/4-2-1439', [
    Track('https://archive.org/download/4-2-1439/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B9%D9%85%20%D9%85%D8%AD%D9%85%D8%AF%20%D8%BA%D8%B1%D8%A7%D8%A8%2027%D9%8012%D9%801438.mp3', 'أذان', 'محمد غراب'),
  ]),
  Muezzin('محمد نوفل', '', 'https://archive.org/details/frdws_331_201801', [
    Track('https://archive.org/download/frdws_331_201801/33_1.mp3', 'أذان', 'محمد نوفل'),
  ]),
  Muezzin('محمود زنقور', '', 'https://archive.org/details/20200716_20200716_1553', [
    Track('https://archive.org/download/20200716_20200716_1553/%D8%A3%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%AC%D9%85%D8%B9%D8%A9%20%20%D9%84%D9%84%D8%A3%D8%AE%20%D9%85%D8%AD%D9%85%D9%88%D8%AF%20%D8%B2%D9%86%D9%82%D9%88%D8%B1.mp3', 'أذان الجمعة', 'محمود زنقور'),
  ]),
  Muezzin('محمود كلداري', 'أذان مكة', 'https://archive.org/details/y_874', [
    Track('https://archive.org/download/y_874/%D9%85%D8%AD%D9%85%D9%88%D8%AF%20%D9%83%D9%84%D8%AF%D8%A7%D8%B1%D9%8A%20%D8%A7%D8%B0%D8%A7%D9%86%20%D9%85%D9%83%D8%A9.mp3', 'أذان مكة', 'محمود كلداري'),
  ]),
  Muezzin('مرزوق الأحمد', '', 'https://archive.org/details/Sajsk9', [
    Track('https://archive.org/download/Sajsk9/%D8%A7%D8%B0%D8%A7%D9%86%20.mp3', 'أذان', 'مرزوق الأحمد'),
  ]),
  Muezzin('منصور الزهراني', '', 'https://archive.org/details/john1232016_outlook', [
    Track('https://archive.org/download/john1232016_outlook/%D8%A3%D8%B0%D8%A7%D9%86%20%D9%85%D9%86%D8%B5%D9%88%D8%B1%20%D8%A7%D9%84%D8%B2%D9%87%D8%B1%D8%A7%D9%86%D9%8A.mp3', 'أذان', 'منصور الزهراني'),
  ]),
  Muezzin('ناصر القطامي', '', 'https://archive.org/details/20240913_20240913_2350', [
    Track('https://archive.org/download/20240913_20240913_2350/%D8%A3%D8%B1%D9%88%D8%B9%20%D9%85%D8%A7%20%D9%82%D8%AF%20%D8%AA%D8%B3%D9%85%D8%B9%D9%87%20%D9%81%D9%8A%20%D8%AD%D9%8A%D8%A7%D8%AA%D9%83%20..%20%D8%A3%D8%B0%D8%A7%D9%86%20%D9%85%D9%86%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%A7%D8%B5%D8%B1%20%D8%A7%D9%84%D9%82%D8%B7%D8%A7%D9%85%D9%8A.m4a', 'أذان', 'ناصر القطامي'),
  ]),
  Muezzin('يونس خوجة', 'الحرم المكي', 'https://archive.org/details/4-9-13MakkahDuhurAdhanSheikhYunusKhoja', [
    Track('https://archive.org/download/4-9-13MakkahDuhurAdhanSheikhYunusKhoja/4-9-13MakkahDuhurAdhanSheikhYunusKhoja.mp3', 'أذان الظهر بمكة', 'يونس خوجة'),
  ]),
  Muezzin('صباح فخري', 'حلب', 'https://commons.wikimedia.org/wiki/File:Call_to_prayer_by_Sabah_Fakhry.mp3', [
    Track('https://upload.wikimedia.org/wikipedia/commons/2/27/Call_to_prayer_by_Sabah_Fakhry.mp3', 'أذان', 'ويكيميديا كومنز'),
  ]),
  Muezzin('عاقب عزيز', '', 'https://commons.wikimedia.org/wiki/File:The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3', [
    Track('https://upload.wikimedia.org/wikipedia/commons/7/7d/The_Adhan_-_Muslim_Call_to_Prayer_-_Aaqib_Azeez.mp3', 'أذان', 'ويكيميديا كومنز'),
  ]),
  Muezzin('المسجد النبوي', 'تسجيل ميداني', 'https://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg', [
    Track('https://upload.wikimedia.org/wikipedia/commons/7/7c/33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg', 'أذان من المسجد النبوي', 'ويكيميديا كومنز'),
  ]),
  Muezzin('مسجد الحسن الثاني', 'الدار البيضاء', 'https://commons.wikimedia.org/wiki/File:Llamada_a_oraci%C3%B3n_Mezquita_Hassan_II.wav', [
    Track('https://upload.wikimedia.org/wikipedia/commons/9/9c/Llamada_a_oraci%C3%B3n_Mezquita_Hassan_II.wav', 'أذان من مسجد الحسن الثاني', 'ويكيميديا كومنز'),
  ]),
  Muezzin('محمد جازي', 'مؤذن', 'https://archive.org/details/y-2meta.app-....-320-kbps', [
    Track('https://archive.org/download/y-2meta.app-....-320-kbps/Y2meta.app%20-%20%D8%A7%D9%84%D8%A7%D8%B0%D8%A7%D9%86%20%D8%A7%D9%84%D8%B0%D9%8A%20%D8%A8%D8%AD%D8%AB%20%D8%B9%D9%86%D9%87%20%D8%A7%D9%84%D8%AC%D9%85%D9%8A%D8%B9%20%D9%83%D8%A7%D9%85%D9%84%20%D8%A8%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D9%85%D8%A4%D8%B0%D9%86%20%D9%85%D8%AD%D9%85%D8%AF%20%D8%AC%D8%A7%D8%B2%D9%8A%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D9%84%D9%87%20....%E2%9D%A4%EF%B8%8F%F0%9F%A4%8D%20%28320%20kbps%29.mp3', 'أذان كامل', 'محمد جازي'),
  ]),
];

class Mubtahil {
  const Mubtahil(this.name, this.sub, this.itemUrl, this.tracks);
  final String name, sub, itemUrl;
  final List<Track> tracks;
}

const List<Mubtahil> kMubtahilin = [
Mubtahil('طه الفشني', 'مبتهل مصري · تسجيلات الإذاعة', 'https://archive.org/details/Sheikh-Taha-Al-Fashni-Ibtihalat', [
    Track('https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D8%A2%D8%AE%D8%B0%20%D8%A8%D8%A7%D9%84%D8%B1%D9%88%D8%AD%20%D9%85%D9%86%D9%89%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3''', 'آخذ بالروح منى طه الفشني ابتهالات', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D8%A3%D8%A8%D8%AA%D8%BA%D9%89%20%D8%AF%D9%88%D9%85%D8%A7%20%D8%B1%D8%B6%D8%A7%D9%83%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3''', 'أبتغى دوما رضاك طه الفشني ابتهالات', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D8%A3%D9%84%D8%A7%20%D8%B2%D8%B9%D9%85%D8%AA%20%D9%84%D9%8A%D9%84%D9%89%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3''', 'ألا زعمت ليلى طه الفشني ابتهالات', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D8%A3%D9%86%D8%AA%20%D9%84%D9%84%D8%A5%D8%AD%D8%B3%D8%A7%D9%86%20%D8%A3%D9%87%D9%84%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3''', 'أنت للإحسان أهل طه الفشني ابتهالات', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D8%A5%D9%84%D9%87%D9%8A%20%D8%A3%D9%86%D8%AA%20%D9%85%D9%88%D9%84%D8%A7%D9%86%D8%A7%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3''', 'إلهي أنت مولانا طه الفشني ابتهالات', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D9%85%D8%A7%D9%84%D9%83%20%D8%A7%D9%84%D9%85%D9%84%D9%83%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3''', 'مالك الملك طه الفشني ابتهالات', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Taha-Al-Fashni-Ibtihalat/%D9%8A%D8%A7%20%D8%A3%D9%8A%D9%87%D8%A7%20%D8%A7%D9%84%D9%85%D8%AE%D8%AA%D8%A7%D8%B1%20%D8%AB%D9%85%20%D8%AD%D8%A8%20%D8%A7%D9%84%D8%AD%D8%B3%D9%8A%D9%86%20%20%20%D8%B7%D9%87%20%D8%A7%D9%84%D9%81%D8%B4%D9%86%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA.mp3''', 'يا أيها المختار ثم حب الحسين طه الفشني ابتهالات', 'مبتهل مصري · تسجيلات الإذاعة'),
  ]),
Mubtahil('كامل يوسف البهتيمي', 'مبتهل مصري', 'https://archive.org/details/bahtimi_202509', [
    Track('https://archive.org/download/bahtimi_202509/02%20-%20%D9%8A%D8%A7%20%D9%86%D8%A8%D9%8A%D8%A7%20%D8%B3%D9%85%D8%AA%20%D8%A8%D9%83%20%D8%A7%D9%84%D8%B9%D9%84%D9%8A%D8%A7%D8%A1%20-%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%83%D8%A7%D9%85%D9%84%20%D9%8A%D9%88%D8%B3%D9%81%20%D8%A7%D9%84%D8%A8%D9%87%D8%AA%D9%8A%D9%85%D9%8A.mp3''', 'يا نبيا سمت بك العلياء - الشيخ كامل يوسف البهتيمي', 'مبتهل مصري'),
    Track('https://archive.org/download/bahtimi_202509/04%20-%20%D9%87%D9%84%20%D8%BA%D9%8A%D8%B1%20%D8%A8%D8%A7%D8%A8%D9%83%20%D9%84%D9%84%D9%85%D8%A4%D9%85%D9%84%20%D8%A8%D8%A7%D8%A8%20-%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%83%D8%A7%D9%85%D9%84%20%D9%8A%D9%88%D8%B3%D9%81%20%D8%A7%D9%84%D8%A8%D9%87%D8%AA%D9%8A%D9%85%D9%8A.mp3''', 'هل غير بابك للمؤمل باب - الشيخ كامل يوسف البهتيمي', 'مبتهل مصري'),
    Track('https://archive.org/download/bahtimi_202509/08%20-%20%D8%B3%D8%B1%D9%8A%D8%AA%20%D9%85%D9%86%20%D8%AD%D8%B1%D9%85%20%D9%84%D9%8A%D9%84%D8%A7%D9%8B%20-%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%83%D8%A7%D9%85%D9%84%20%D9%8A%D9%88%D8%B3%D9%81%20%D8%A7%D9%84%D8%A8%D9%87%D8%AA%D9%8A%D9%85%D9%8A.mp3''', 'سريت من حرم ليلاً - الشيخ كامل يوسف البهتيمي', 'مبتهل مصري'),
    Track('https://archive.org/download/bahtimi_202509/12%20-%20%D8%A3%D9%87%D9%88%D8%A7%D9%83%D9%90%20%D9%8A%D8%A7%20%D9%83%D8%B9%D8%A8%D8%A9%20%D8%A7%D9%84%D8%A7%D9%86%D9%88%D8%A7%D8%B1%20-%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%83%D8%A7%D9%85%D9%84%20%D9%8A%D9%88%D8%B3%D9%81%20%D8%A7%D9%84%D8%A8%D9%87%D8%AA%D9%8A%D9%85%D9%8A.mp3''', 'أهواكِ يا كعبة الانوار - الشيخ كامل يوسف البهتيمي', 'مبتهل مصري'),
  ]),
Mubtahil('عبدالسميع بيومي', 'مبتهل مصري · تسجيلات الإذاعة', 'https://archive.org/details/Sheikh-Abdulsameem-Bayoumi-Ibtihalat', [
    Track('https://archive.org/download/Sheikh-Abdulsameem-Bayoumi-Ibtihalat/%D8%AA%D8%A8%D8%A7%D8%B1%D9%83%20%D8%A7%D9%84%D9%84%D9%87%20%20%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D8%B3%D9%85%D9%8A%D8%B9%20%D8%A8%D9%8A%D9%88%D9%85%D9%8A%20%20%20%D9%85%D9%86%20%D8%AA%D8%B3%D8%AC%D9%8A%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9%20%D9%81%D9%8A%20%D8%A7%D9%84%D8%AE%D9%85%D8%B3%D9%8A%D9%86%D9%8A%D8%A7%D8%AA.mp3''', 'تبارك الله الشيخ عبدالسميع بيومي من تسجيلات الإذاعة في الخمس', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Abdulsameem-Bayoumi-Ibtihalat/%D8%B1%D8%A8%20%D8%A7%D9%84%D8%B3%D9%85%D9%88%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B9%D9%84%D9%8A%20%20%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D8%B3%D9%85%D9%8A%D8%B9%20%D8%A8%D9%8A%D9%88%D9%85%D9%8A%20%20%20%D9%85%D9%86%20%D8%AA%D8%B3%D8%AC%D9%8A%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9.mp3''', 'رب السموات العلي الشيخ عبدالسميع بيومي من تسجيلات الإذاعة', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Abdulsameem-Bayoumi-Ibtihalat/%D9%85%D8%A7%20%D9%81%D9%8A%20%D8%A7%D9%84%D9%88%D8%AC%D9%88%D8%AF%20%D8%B3%D9%88%D8%A7%D9%83%20%20%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D8%B3%D9%85%D9%8A%D8%B9%20%D8%A8%D9%8A%D9%88%D9%85%D9%8A%20%20%20%D9%85%D9%86%20%D8%AA%D8%B3%D8%AC%D9%8A%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9.mp3''', 'ما في الوجود سواك الشيخ عبدالسميع بيومي من تسجيلات الإذاعة', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Abdulsameem-Bayoumi-Ibtihalat/%D9%85%D9%88%D9%84%D8%A7%D9%8A%20%20%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D8%B3%D9%85%D9%8A%D8%B9%20%D8%A8%D9%8A%D9%88%D9%85%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%20%D9%81%D8%AC%D8%B1%20%D9%81%D9%8A%20%D8%A7%D9%84%D8%B3%D8%A8%D8%B9%D9%8A%D9%86%D9%8A%D8%A7%D8%AA%20%20%20%D8%AD%D8%B5%D8%B1%D9%8A%D9%8B%D8%A7.mp3''', 'مولاي الشيخ عبدالسميع بيومي ابتهال فجر في السبعينيات حصريًا', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/Sheikh-Abdulsameem-Bayoumi-Ibtihalat/%D9%8A%D8%A7%20%D8%A5%D9%84%D9%87%D9%8A%20%D8%A7%D8%AA%D9%8A%D8%AA%20%D8%A8%D8%A7%D8%A8%D9%83%20%D8%A7%D8%AF%D8%B9%D9%88%D8%A7%20%20%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D8%B3%D9%85%D9%8A%D8%B9%20%D8%A8%D9%8A%D9%88%D9%85%D9%8A%20%20%20%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%20%D9%81%D8%AC%D8%B1%20%D9%81%D9%8A%20%D8%A7%D9%84%D8%B3%D8%AA%D9%8A%D9%86%D9%8A%D8%A7%D8%AA%20%20%20%D8%AD%D8%B5%D8%B1%D9%8A%D9%8B%D8%A7.mp3''', 'يا إلهي اتيت بابك ادعوا الشيخ عبدالسميع بيومي ابتهال فجر في', 'مبتهل مصري · تسجيلات الإذاعة'),
  ]),
Mubtahil('نصر الدين طوبار', 'مبتهل مصري · تسجيلات الإذاعة', 'https://archive.org/details/www.arabp-2p.net_20240615_1050', [
    Track('https://archive.org/download/www.arabp-2p.net_20240615_1050/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D8%B1%D8%AD%D9%85%D9%87%20%D8%A7%D9%84%D9%84%D9%87/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%AE%D8%A7%D8%B1%D8%AC%D9%8A%D8%A9/%D8%A3%D9%85%D9%86%20%D9%8A%D8%AC%D9%8A%D8%A8%20%D8%A7%D9%84%D9%85%D8%B6%D8%B7%D8%B1.mp3''', 'أمن يجيب المضطر', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615_1050/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D8%B1%D8%AD%D9%85%D9%87%20%D8%A7%D9%84%D9%84%D9%87/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%BA%D9%8A%D8%B1%20%D8%A7%D9%84%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9/%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A7%D8%B3%D8%AA%D8%AF%D9%8A%D9%88%20%D9%88%D8%A7%D9%84%D9%85%D8%B3%D8%AC%D9%84%D8%A9%20%D9%85%D9%86%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9/%D8%A3%D9%86%D8%A7%20%D8%A7%D9%84%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D9%85%D9%82%D8%B1%20%D8%A8%D9%83%D9%84%20%D8%B0%D9%86%D8%A8.mp3''', 'أنا العبد المقر بكل ذنب', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615_1050/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D8%B1%D8%AD%D9%85%D9%87%20%D8%A7%D9%84%D9%84%D9%87/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%BA%D9%8A%D8%B1%20%D8%A7%D9%84%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9/%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A7%D8%B3%D8%AA%D8%AF%D9%8A%D9%88%20%D9%88%D8%A7%D9%84%D9%85%D8%B3%D8%AC%D9%84%D8%A9%20%D9%85%D9%86%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9/%D8%AD%D8%B3%D8%A8%D9%8A%20%D8%B1%D8%B6%D8%A7%D9%83%20%D9%88%D9%84%D8%A7%20%D8%A3%D8%B1%D8%AC%D9%88%20%D8%B3%D9%88%D8%A7%D9%83%20%D8%A8%D8%AC%D9%88%D8%AF%D8%A9%20%D8%B9%D8%A7%D9%84%D9%8A%D8%A9%20%D8%AC%D8%AF%D8%A7.mp3''', 'حسبي رضاك ولا أرجو سواك بجودة عالية جدا', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615_1050/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D8%B1%D8%AD%D9%85%D9%87%20%D8%A7%D9%84%D9%84%D9%87/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%BA%D9%8A%D8%B1%20%D8%A7%D9%84%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9/%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A7%D8%B3%D8%AA%D8%AF%D9%8A%D9%88%20%D9%88%D8%A7%D9%84%D9%85%D8%B3%D8%AC%D9%84%D8%A9%20%D9%85%D9%86%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9/%D9%82%D8%B7%D8%B1%D8%A9%20%D9%85%D9%86%20%D9%86%D8%AF%D8%A7%D9%83%20%D8%AA%D8%B1%D9%88%D9%8A%20%D8%BA%D9%84%D9%8A%D9%84%D9%8A.mp3''', 'قطرة من نداك تروي غليلي', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615_1050/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D8%B1%D8%AD%D9%85%D9%87%20%D8%A7%D9%84%D9%84%D9%87/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%BA%D9%8A%D8%B1%20%D8%A7%D9%84%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9/%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A7%D8%B3%D8%AA%D8%AF%D9%8A%D9%88%20%D9%88%D8%A7%D9%84%D9%85%D8%B3%D8%AC%D9%84%D8%A9%20%D9%85%D9%86%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9/%D9%85%D8%AC%D9%8A%D8%A8%20%D8%A7%D9%84%D8%B3%D8%A7%D8%A6%D9%84%D9%8A%D9%86%20%D8%A8%D8%AC%D9%88%D8%AF%D8%A9%20%D8%B9%D8%A7%D9%84%D9%8A%D8%A9%20%D8%AC%D8%AF%D8%A7.mp3''', 'مجيب السائلين بجودة عالية جدا', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615_1050/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D9%86%D8%B5%D8%B1%20%D8%A7%D9%84%D8%AF%D9%8A%D9%86%20%D8%B7%D9%88%D8%A8%D8%A7%D8%B1%20%D8%B1%D8%AD%D9%85%D9%87%20%D8%A7%D9%84%D9%84%D9%87/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%BA%D9%8A%D8%B1%20%D8%A7%D9%84%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9/%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%A7%D8%B3%D8%AA%D8%AF%D9%8A%D9%88%20%D9%88%D8%A7%D9%84%D9%85%D8%B3%D8%AC%D9%84%D8%A9%20%D9%85%D9%86%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D8%A9/%D9%8A%D8%A7%20%D9%85%D8%A7%D9%84%D9%83%20%D8%A7%D9%84%D9%85%D9%84%D9%83%20%D8%A3%D9%86%D8%AA%20%D8%A7%D9%84%D9%85%D8%B3%D8%AA%D8%AC%D8%A7%D8%B1%20%D8%A8%D9%87.mp3''', 'يا مالك الملك أنت المستجار به', 'مبتهل مصري · تسجيلات الإذاعة'),
  ]),
Mubtahil('سيد النقشبندي', 'مبتهل مصري · تسجيلات الإذاعة', 'https://archive.org/details/www.arabp-2p.net_20240615', [
    Track('https://archive.org/download/www.arabp-2p.net_20240615/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A/%D8%A7%D9%84%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A7%D8%AA/%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A7%D8%AA%20%D9%85%D9%86%20%D8%A5%D9%86%D8%AA%D8%A7%D8%AC%20%D8%B4%D8%B1%D9%83%D8%A9%20%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D9%82%D8%A7%D9%87%D8%B1%D8%A9/%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A9%20%D9%81%D9%8A%20%D8%AD%D8%A8%D9%83%20%D8%B1%D8%A8%D9%8A%20%D9%86%D8%AA%D9%81%D8%A7%D9%86%D9%89/01-%20%D9%81%D9%8A%20%D8%AD%D8%A8%D9%83%20%D8%B1%D8%A8%D9%8A%20%D9%86%D8%AA%D9%81%D8%A7%D9%86%D9%89.mp3''', 'في حبك ربي نتفانى', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A/%D8%A7%D9%84%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A7%D8%AA/%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A7%D8%AA%20%D9%85%D9%86%20%D8%A5%D9%86%D8%AA%D8%A7%D8%AC%20%D8%B4%D8%B1%D9%83%D8%A9%20%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D9%82%D8%A7%D9%87%D8%B1%D8%A9/%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A9%20%D8%AF%D8%B9%D8%A7%D8%A1%20%D8%A7%D9%84%D8%B3%D8%A7%D8%A6%D9%84/02-%20%D9%8A%D8%A7%D8%B1%D8%A8%20%D9%83%D8%B1%D9%85%D9%83%20%D8%B9%D9%84%D9%8A%D9%86%D8%A7.mp3''', 'يارب كرمك علينا', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A/%D8%A7%D9%84%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A7%D8%AA/%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A7%D8%AA%20%D9%85%D9%86%20%D8%A5%D9%86%D8%AA%D8%A7%D8%AC%20%D8%B4%D8%B1%D9%83%D8%A9%20%D8%B5%D9%88%D8%AA%20%D8%A7%D9%84%D9%82%D8%A7%D9%87%D8%B1%D8%A9/%D8%A3%D8%B3%D8%B7%D9%88%D8%A7%D9%86%D8%A9%20%D9%81%D9%8A%20%D8%AD%D8%A8%D9%83%20%D8%B1%D8%A8%D9%8A%20%D9%86%D8%AA%D9%81%D8%A7%D9%86%D9%89/03-%20%D8%A7%D9%84%D9%83%D9%88%D9%86%20%D8%B5%D9%84%D8%A7%D8%A9%20%D9%88%D8%AE%D8%B4%D9%88%D8%B9.mp3''', 'الكون صلاة وخشوع', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9%20%28%D8%A7%D9%84%D8%AC%D8%B2%D8%A1%20%D8%A7%D9%84%D8%AB%D8%A7%D9%86%D9%8A%29/%D8%A8%D8%B1%D9%86%D8%A7%D9%85%D8%AC%20%D8%A7%D9%84%D9%84%D9%87%20%D9%84%D8%A7%20%D8%A5%D9%84%D9%87%20%D8%A5%D9%84%D8%A7%20%D8%A7%D9%84%D9%84%D9%87%20%D8%A7%D9%84%D8%A5%D8%B0%D8%A7%D8%B9%D9%8A/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A8%D9%85%D8%B5%D8%A7%D8%AD%D8%A8%D8%A9%20%D8%A2%D9%84%D8%A9%20%D8%A7%D9%84%D9%86%D8%A7%D9%8A/%D8%A3%D9%84%D8%A7%20%D8%A8%D8%B0%D9%83%D8%B1%20%D8%A7%D9%84%D9%84%D9%87%20%D8%AA%D8%B7%D9%85%D8%A6%D9%86%20%D8%A7%D9%84%D9%82%D9%84%D9%88%D8%A8.mp3''', 'ألا بذكر الله تطمئن القلوب', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%BA%D9%8A%D8%B1%20%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9%20%28%D8%A7%D9%84%D8%AC%D8%B2%D8%A1%20%D8%A7%D9%84%D8%A3%D9%88%D9%84%29/%D8%A5%D9%84%D9%87%D9%8A%20%D8%A3%D9%86%D8%AA%20%D8%B0%D9%88%20%D9%81%D8%B6%D9%84%20%D9%88%20%D9%85%D9%86.mp3''', 'إلهي أنت ذو فضل و من', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/www.arabp-2p.net_20240615/%D8%A7%D9%84%D9%85%D9%83%D8%AA%D8%A8%D8%A9%20%D8%A7%D9%84%D8%B4%D8%A7%D9%85%D9%84%D8%A9%20%20%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%B4%D9%8A%D8%AE%20%D8%B3%D9%8A%D8%AF%20%D8%A7%D9%84%D9%86%D9%82%D8%B4%D8%A8%D9%86%D8%AF%D9%8A/%D8%A7%D9%84%D8%A7%D8%A8%D8%AA%D9%87%D8%A7%D9%84%D8%A7%D8%AA%20%D8%A7%D9%84%D8%BA%D9%8A%D8%B1%20%D9%85%D9%88%D8%B3%D9%8A%D9%82%D9%8A%D8%A9%20%28%D8%A7%D9%84%D8%AC%D8%B2%D8%A1%20%D8%A7%D9%84%D8%A3%D9%88%D9%84%29/%D8%A5%D9%84%D9%87%D9%8A%20%D8%A5%D9%86%20%D9%8A%D9%83%D9%86%20%D8%B0%D9%86%D8%A8%D9%8A%20%D8%B9%D8%B8%D9%8A%D9%85%D8%A7%D9%8B%20%D9%81%D8%B9%D9%81%D9%88%D9%83%20%D9%8A%D8%A7%20%D8%A5%D9%84%D9%87%20%D8%A7%D9%84%D9%83%D9%88%D9%86%20%D8%A3%D8%B9%D8%B8%D9%85.mp3''', 'إلهي إن يكن ذنبي عظيماً فعفوك يا إله الكون أعظم', 'مبتهل مصري · تسجيلات الإذاعة'),
  ]),
Mubtahil('محمد عمران', 'مبتهل مصري · تسجيلات الإذاعة', 'https://archive.org/details/3emran_20250909', [
    Track('https://archive.org/download/3emran_20250909/02%20%D8%A5%D9%86%20%D9%8A%D9%83%D9%86%20%D8%B0%D9%86%D8%A8%D9%8A%20%D8%B9%D8%B8%D9%8A%D9%85%D8%A7.mp3''', 'إن يكن ذنبي عظيما', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/3emran_20250909/21%20%D9%82%D8%B5%D8%AF%D8%AA%20%D8%A8%D8%A7%D8%A8%20%D8%A7%D9%84%D8%B1%D8%AC%D8%A7.mp3''', 'قصدت باب الرجا', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/3emran_20250909/26%20%D9%85%D9%86%20%D8%B0%D8%A7%20%D8%B3%D9%88%D8%A7%D9%83.mp3''', 'من ذا سواك', 'مبتهل مصري · تسجيلات الإذاعة'),
    Track('https://archive.org/download/3emran_20250909/29%20%D9%8A%D8%A7%20%D8%A3%D9%8A%D9%87%D8%A7%20%D8%A7%D9%84%D9%85%D8%AE%D8%AA%D8%A7%D8%B1.mp3''', 'يا أيها المختار', 'مبتهل مصري · تسجيلات الإذاعة'),
  ]),
];

const List<Mubtahil> kQurraLocal = [
  Mubtahil('عبد الرحمن مسعد', 'تلاوات مختارة', 'https://archive.org/details/a2025112aaaaa5', [
    Track('https://archive.org/download/a2025112aaaaa5/032%20-%20%D8%A7%D9%84%D8%B3%D8%AC%D8%AF%D8%A9.mp3', 'سورة السجدة', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/049%20-%20%D8%A7%D9%84%D8%AD%D8%AC%D8%B1%D8%A7%D8%AA.mp3', 'سورة الحجرات', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/067%20-%20%D8%A7%D9%84%D9%85%D9%84%D9%83.mp3', 'سورة الملك', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/073%20-%20%D8%A7%D9%84%D9%85%D8%B2%D9%85%D9%84.mp3', 'سورة المزمل', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/078%20-%20%D8%A7%D9%84%D9%86%D8%A8%D8%A3.mp3', 'سورة النبأ', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/087%20-%20%D8%A7%D9%84%D8%A3%D8%B9%D9%84%D9%89.mp3', 'سورة الأعلى', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/088%20-%20%D8%A7%D9%84%D8%BA%D8%A7%D8%B4%D9%8A%D8%A9.mp3', 'سورة الغاشية', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/100%20-%20%D8%A7%D9%84%D8%B9%D8%A7%D8%AF%D9%8A%D8%A7%D8%AA.mp3', 'سورة العاديات', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/107%20-%20%D8%A7%D9%84%D9%85%D8%A7%D8%B9%D9%88%D9%86.mp3', 'سورة الماعون', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/%D8%A7%D9%8A%D8%A9%20%D8%A7%D9%84%D9%83%D8%B1%D8%B3%D9%8A%20%D9%88%20%D8%A7%D9%84%D9%85%D8%B9%D9%88%D8%B0%D8%A7%D8%AA%20%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF%20%20%202024.mp3', 'آية الكرسي والمعوذات', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/%D8%AA%D9%84%D8%A7%D9%88%D8%A9%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D8%A8%D9%82%D8%B1%D8%A9%20%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF%20%202024.mp3', 'تلاوة من سورة البقرة', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/%D8%AA%D9%84%D8%A7%D9%88%D8%A9%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D9%81%D8%B1%D9%82%D8%A7%D9%86%20%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF%20%202024.mp3', 'تلاوة من سورة الفرقان', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/%D8%AA%D9%84%D8%A7%D9%88%D8%A9%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D9%86%D9%85%D9%84%20%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF%20%202023.mp3', 'تلاوة من سورة النمل', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/%D8%AA%D9%84%D8%A7%D9%88%D8%A9%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D9%8A%D9%88%D9%86%D8%B3%20%20%D8%B9%D8%A8%D8%AF%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF%20%202023.mp3', 'تلاوة من سورة يونس', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/%D8%AD%D8%B5%D8%B1%D9%8A%D8%A7%D9%8B%20%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D9%8A%D9%88%D9%86%D8%B3%20%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF%20%202023.mp3', 'حصرياً من سورة يونس', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/a2025112aaaaa5/%D8%AE%D9%88%D8%A7%D8%AA%D9%8A%D9%85%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D9%86%D9%85%D9%84%20%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF%20%202023.mp3', 'خواتيم سورة النمل', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/3_20240304_20240304/%D9%85%D8%A7%20%D8%AA%D9%8A%D8%B3%D8%B1%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D8%B1%D8%B9%D8%AF%203%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF.mp3', 'تلاوة من سورة الرعد', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/20240304_20240304_0827/%D9%85%D8%A7%20%D8%AA%D9%8A%D8%B3%D8%B1%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D9%86%D9%88%D8%B1%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF.mp3', 'تلاوة من سورة النور', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/20240304_20240304_1231/%D8%AE%D9%88%D8%A7%D8%AA%D9%8A%D9%85%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D9%86%D9%85%D9%84%20_%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF.mp3', 'خواتيم سورة النمل', 'عبد الرحمن مسعد'),
    Track('https://archive.org/download/2_20240304_20240304/%D9%85%D8%A7%20%D8%AA%D9%8A%D8%B3%D8%B1%20%D9%85%D9%86%20%D8%B3%D9%88%D8%B1%D8%A9%20%D8%A7%D9%84%D9%86%D8%AD%D9%84%202%20%D8%B9%D8%A8%D8%AF%20%D8%A7%D9%84%D8%B1%D8%AD%D9%85%D9%86%20%D9%85%D8%B3%D8%B9%D8%AF.mp3', 'تلاوة من سورة النحل', 'عبد الرحمن مسعد'),
  ]),
];

const List<String> kRoomTypes = ['قرآن', 'ابتهالات', 'أناشيد', 'قراءة وتجويد', 'أذان'];
