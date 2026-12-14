/// Language state and the small translation layer.
///
/// Arabic is the source language: every user-visible string stays written in
/// Arabic in the code, and [t] swaps it for the chosen language. A string with
/// no translation yet falls back to Arabic, so nothing ever disappears.
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';

import 'i18n_full.dart';
import 'i18n_more.dart';
import 'langs.dart';

String gLang = 'ar';

/// Bumped whenever the language changes so the whole app rebuilds.
final ValueNotifier<int> langTick = ValueNotifier<int>(0);

String langName(String code) {
  for (final l in kLangs) {
    if (l.code == code) return gLang == 'ar' ? l.ar : l.en;
  }
  return code;
}

bool get isArabic => gLang == 'ar';

/// The languages with a full translation map, in the order they were added.
const List<String> kTranslated = <String>['en', 'tr', 'ur', 'id', 'fr', 'de', 'bn', 'ru', 'es', 'fa', 'ms', 'sw', 'ha', 'pt', 'zh', 'hi', 'az', 'uz', 'so', 'ps', 'ckb', 'sd', 'ug', 'it', 'nl', 'sv', 'pl', 'cs', 'sk', 'hu', 'ro', 'el', 'uk', 'ta', 'te', 'mr', 'vi', 'ja', 'ko', 'th', 'gu', 'kn', 'ml', 'pa', 'or', 'my', 'ne', 'si', 'am', 'yo', 'ig', 'zu', 'kk', 'ky', 'ka', 'hy', 'sq', 'sr', 'hr', 'bs', 'mk', 'bg', 'sl', 'lt', 'lv', 'et', 'fi', 'da', 'no', 'be', 'mn', 'tg', 'tk', 'mg', 'mt', 'wo', 'ff', 'bm', 'xh', 'ti', 'tt', 'ba', 'ce', 'av', 'kum', 'lez', 'os', 'ab', 'kv', 'udm', 'mhr', 'myv', 'crh', 'gag', 'kbd', 'krc', 'nog', 'lbe', 'sah', 'tyv'];

String t(String ar) {
  if (gLang == 'ar') return ar;
  final en = kEn[ar];
  if (en == null) return ar;
  final v = kFull[gLang]?[en] ?? kMore[gLang]?[en];
  return (v != null && v.isNotEmpty) ? v : en;
}

/// The languages the app is really translated into: Arabic, English and every
/// language with a complete map in i18n_full.dart. The picker offers only
/// these, so a language in the list is never just a name.
final Set<String> kReadyLangs = <String>{
  'ar',
  'en',
};

/// The ready languages that Flutter itself has Material strings for. Anything
/// else keeps our own translation and falls back to Arabic system menus.
const Set<String> kMaterialLangs = <String>{
  'ar', 'en', 'es', 'pt', 'ru', 'id', 'ms', 'ur', 'uk', 'nb', 'tr', 'fr',
  'de', 'fa', 'hi', 'bn', 'zh', 'ja', 'sw', 'it', 'ko', 'nl',
};

/// A language code as a Flutter locale, so "pt_BR" becomes pt_BR and not a
/// language called "pt_BR".
Locale localeOf(String code) {
  final p = code.split('_');
  return p.length == 2 ? Locale(p[0], p[1]) : Locale(p[0]);
}

/// Right-to-left languages the app can display.
const Set<String> kRtl = <String>{'ar', 'ur', 'fa', 'ps', 'ckb', 'sd', 'ug'};
bool get isRtl => kRtl.contains(gLang);

/// Text that carries a value, such as a count or a name. The Arabic source is
/// the key and the braces are filled in after translating, so a language can
/// order the sentence its own way.
String tp(String ar, Map<String, String> vars) {
  var out = t(ar);
  for (final e in vars.entries) {
    out = out.replaceAll('{${e.key}}', e.value);
  }
  return out;
}

const Map<String, String> kEn = <String, String>{
  'تعليم التجويد ومخارج الحروف': 'Tajweed and Makharij al-Huruf',
  'حلقات': 'lessons',
  'يتفتح بعد إنهاء «{title}»': 'Opens after finishing "{title}"',
  'الدورة دي بتتفتح بعد إنهاء «{title}»': 'This course opens after finishing "{title}"',
  'تم فتح الدورة التعليمية «{title}»': 'The course "{title}" is now open',
  'تم الانتهاء من الدورة التعليمية': 'I have finished this course',
  'بنجهّز الدورة…': 'Getting the course ready…',
  'الحلقة مش راضية تفتح': 'The episode will not open',
  'الجودة': 'Quality',
  'تفاصيل: {code}': 'Details: {code}',
  'فيه مشكلة في النت': 'There is a problem with the connection',
  'مش قادرين نوصل للسيرفر عشان نتأكد من التحديث. اتأكد من الاتصال وجرب تاني.':
      'Cannot reach the server to check for the update. Check the connection and try again.',
  'ميجا': 'MB',
  'كيلو': 'KB',
  'إصدار {v}': 'Version {v}',
  'حجم التحديث: {size}': 'Update size: {size}',
  'الجديد في هذا الإصدار': 'What is new',
  'تحديث': 'Update',
  'بننزّل التحديث…': 'Downloading the update…',
  '{done} من {total}': '{done} of {total}',
  'التحديث مش راضي ينزل': 'The update will not download',
  'حاول تاني': 'Try again',
  'كمّل على النسخة الحالية': 'Carry on with the current version',
  'فيه تحديث لازم تنزّله قبل ما تكمّل': 'There is an update to install before you carry on',
  'حذف الملف؟': 'Delete the file?',
  'هل أنت متأكد من الحذف؟ لو حذفته هتحتاج تنزّله تاني من النت.':
      'Are you sure? Once it is gone you will have to download it again.',
  'لا، سيبه': 'No, keep it',
  'نعم، احذفه': 'Yes, delete it',
  'تسميع': 'Tasmee',
  'اقرأ من حفظك': 'Recite from memory',
  'إخفاء': 'Hide',
  'إظهار': 'Show',
  'ابحث عن سورة…': 'Find a surah…',
  'إعدادات التسميع': 'Tasmee settings',
  'ما يعديش غير لما يقول صح': 'Does not move on until it is right',
  'يقف عند الكلمة الغلط ولا يكمّل غير لما ينطقها صح': 'Stops at the word you missed and waits until you say it right',
  'حد التسامح': 'Tolerance',
  'كل ما قلّ، بقى أسهل في اعتبار الكلمة صح': 'Lower is more forgiving',

  'انتهى وقت الفجر':
      'The Fajr time is over',
  'إشعار بوقت الشروق، من غير أذان.':
      'A notification at sunrise, with no adhan.',
  'إشعار':
      'Alert',
  'الأذان الآن':
      'The adhan is now',
  'فاضل {n} على {p}':
      '{n} left until {p}',
  'دقيقة':
      'minute',
  'دقائق':
      'minutes',
  'التنبيه قبل الصلاة':
      'Reminder before the prayer',
  'المؤذن':
      'Muezzin',
  'الأذان مقفول لهذا الوقت. تقدر تفتحه في أي وقت.':
      'The adhan is off for this prayer. You can turn it on any time.',
  'بدون تنبيه':
      'No reminder',
  'قبل {n}':
      '{n} before',
  'الإشعارات مقفولة. عشان تسمع الأذان في وقته، لازم تسمح بيها للتطبيق.':
      'Notifications are off. To hear the adhan on time, allow them for the app.',
  'اسمح':
      'Allow',
  'الموبايل بيمنع التنبيهات الدقيقة، فالأذان ممكن يتأخر. افتح الإعدادات واسمح بالتطبيق.':
      'The phone blocks exact alarms, so the adhan may be late. Open the settings and allow the app.',
  'افتح الإعدادات':
      'Open settings',
  'نزول مستمر بالصفحات': 'Continuous scrolling',
  'تقليب الصفحات جانبًا': 'Turn pages sideways',
  'سكون': 'Sakin',
  'أذكار الصباح والمساء بصوت محمد جمعة، من OpenDua، بترخيص CC BY 4.0:': 'Morning and evening adhkar in Muhammad Jumah\'s voice, from OpenDua, under CC BY 4.0:',
  'حصن المسلم': 'Fortress of the Muslim',
  'قائمة الأذكار': 'Adhkar list',
  'اضغط للعد': 'Tap to count',
  'خلصت': 'Done',
  '{n} ذكرًا': '{n} dhikr',
  '{done} من {all}': '{done} of {all}',
  'حسابك مجدول للحذف': 'Your account is scheduled for deletion',
  'سيبه يتحذف': 'Let it be deleted',
  'استعادة الحساب': 'Restore account',
  'حسابك مجدول للحذف. لو غيرت رأيك، اضغط دخول تاني واختار «استعادة الحساب».':
      'Your account is scheduled for deletion. If you change your mind, tap sign in again and choose "Restore account".',
  'كل ما يحتاجه المسلم': 'Everything a Muslim needs',
  'ادخل بحساب جوجل عشان تكمّل': 'Sign in with Google to continue',
  'الدخول بحساب جوجل': 'Sign in with Google',
  'تحديد الصورة': 'Crop photo',
  'حفظ': 'Save',
  'اضغط مطولًا على آية النهاية': 'Press and hold the ayah to stop at',
  'أو اختر من القائمة': 'Or pick from the list',
  'تبدأ من هذه الآية، ثم تضغط مطولًا على آية النهاية في الصفحة': 'Starts at this ayah; then press and hold the ayah to stop at, on the page',
  'من آية ... إلى آية ...': 'From ayah ... to ayah ...',
  'بصوت القارئ': 'Recited by',
  'القارئ': 'Reciter',
  'اختيار القارئ': 'Choose the reciter',
  'الآيتان على صفحتين مختلفتين': 'The two ayahs are on different pages',
  'الآيتان على صفحة واحدة': 'Both ayahs are on one page',
  'رملي هادئ': 'Quiet sand',
  'التفسير الميسر': 'Al-Muyassar tafsir',
  'تعذر جلب التفسير، تحقق من الاتصال': 'The tafsir could not be loaded. Check the connection.',
  'إعادة': 'Retry',
  'جارٍ الجلب': 'Loading',
  'المصدر: التفسير الميسر، مجمع الملك فهد': 'Source: Al-Muyassar, King Fahd Complex',
  'السورة': 'Surah',
  'الصفحة': 'Page',
  'آية واحدة': 'One ayah',
  'تشغيل السورة كاملة': 'Play the whole surah',
  'تشغيل الصفحة': 'Play the page',
  'التاريخ الهجري': 'Hijri date',
  'زي أم القرى': 'Same as Umm al-Qura',
  'متقدم {n} يوم': '{n} day(s) ahead',
  'متأخر {n} يوم': '{n} day(s) behind',
  'اضغط مطولًا على آية لحفظها بلون': 'Press and hold an ayah to save it in a colour',
  'لا آيات محفوظة بعد': 'No saved ayahs yet',
  'الآيات المحفوظة': 'Saved ayahs',
  'رواية': 'Edition',
  'كل قارئ هنا يُقرأ آية آية': 'Every reciter here plays ayah by ayah',
  'التغيير يمشي على الحلقة اللي بعدها': 'The change applies from the next episode',
  'آخر حاجة سمعتها': 'The last thing you heard',
  'إلى': 'To',
  'من': 'From',
  'الآية': 'Ayah',
  'صفحة': 'Page',
  'بصوت': 'Voice',
  'تشغيل الآية': 'Play ayah',
  'الصفحة كاملة': 'Whole page',
  'متابعة بعد نهاية الصفحة': 'Carry on past the page end',
  'تشغيل الصفحة يكمل في الصفحات التالية حتى نهاية السورة': 'The page keeps playing into the following pages until the surah ends',
  'من الآية إلى الآية': 'From ayah to ayah',
  'تشغيل المقطع': 'Play the range',
  'التكرار': 'Repeat',
  'تكرار الصفحة': 'Repeat the page',
  'الصفحة تعيد نفسها، وتكرار الآية يرجع إلى مرة': 'The page loops, and ayah repeat goes back to once',
  'علامة الحفظ': 'Bookmark',
  'إزالة': 'Remove',
  'اسحب وقرّب لحد ما الجزء اللي عايزه يبان في الدايرة':
      'Drag and zoom until the part you want shows in the circle',
  'تاريخ الميلاد': 'Date of birth',
  'بياناتك': 'Your details',
  'اكتب بياناتك عشان نكمل. مش هتقدر تعدي من غيرها.':
      "Fill in your details to continue. You can't skip this.",
  'بنفحص الصورة…': 'Checking the photo…',
  'أضف صورة': 'Add a photo',
  'غيّر الصورة': 'Change photo',
  'ممنوع تحط صورة فيها حاجة غير لائقة. الصورة بتتفحص قبل ما التسجيل يكمل، ولو مش مناسبة هنطلب منك صورة عادية تانية.':
      "No inappropriate photos. Your photo is checked before sign-up completes; if it isn't suitable we'll ask for another normal photo.",
  'الاسم': 'Name',
  'النوع': 'Gender',
  'ذكر': 'Male',
  'أنثى': 'Female',
  'السن والجنس مش هيتغيروا بعد التسجيل.': "Age and gender can't be changed after sign-up.",
  'الدولة': 'Country',
  'اختر الدولة': 'Choose your country',
  'متابعة': 'Continue',
  'اكتب اسمك الأول': 'Enter your first name',
  'القرآن والأذان والابتهالات.\nاستمع، واسمك يفضل على جهازك.':
      'Quran, adhan and supplications.\nListen, and your name stays on your device.',
  'اسمك': 'Your name',
  'اكتب اسمك': 'Enter your name',
  'مفيش حساب ومفيش بريد. الاسم بيتحفظ على الموبايل بس.':
      'No account, no email. The name is saved on your phone only.',
  'مصر': 'Egypt',
  'السعودية': 'Saudi Arabia',
  'الإمارات': 'UAE',
  'الكويت': 'Kuwait',
  'قطر': 'Qatar',
  'اختار بلدك': 'Choose your country',
  'خطوة 2 من 3 · البلد بيظهر في بروفايلك': 'Step 2 of 3 · your country shows on your profile',
  'دوّر على بلدك...': 'Search your country…',
  'الرئيسية': 'Home',
  'المكتبة': 'Library',
  'صوتيات': 'Audio',
  'القرآن الصوتي': 'Quran audio',
  'ريلز': 'Reels',
  'حسابي': 'My account',
  '؟': '?',
  'أهلاً بيك': 'Welcome',
  'تابع الاستماع': 'Keep listening',
  'القرآن والأذان والابتهالات، لكل قارئ ومبتهل صفحته.':
      'Quran, adhan and supplications; every reciter and munshid has a page.',
  'افتح المكتبة': 'Open the library',
  'موسيقى': 'Music',
  'محتوى غير لائق': 'Inappropriate content',
  'سب أو إزعاج': 'Abuse or harassment',
  'محتوى غير دقيق': 'Inaccurate content',
  'مش قرآن': 'Not Quran',
  'تم حفظ البلاغ': 'Report saved',
  'بلّغ عن المقطع': 'Report this clip',
  'اكتب سبب البلاغ في هذا المقطع. البلاغ بيتحفظ على جهازك وبيظهر في حسابك.':
      "Write why you're reporting this clip. The report is saved on your device and shows in your account.",
  'اكتب السبب بالتفصيل...': 'Write the reason in detail…',
  'إرسال البلاغ': 'Send report',
  'إلغاء': 'Cancel',
  'القرآن والأذان': 'Quran and adhan',
  'ابحث عن قارئ': 'Search for a reciter',
  'القرآن': 'Quran',
  'تنزيل': 'Download',
  'تكبير الشاشة': 'Fullscreen',
  'التمرير التلقائي': 'Auto-scroll',
  'حذف التنزيل': 'Delete download',
  'الابتهالات': 'Supplications',
  'الأذان': 'Adhan',
  'تعذر تحميل قائمة القراء': "Couldn't load the reciter list",
  'تلاوة': 'Recitation',
  'تلاوات الحرم': 'Haram Recitations',
  'مصدر الصورة': 'Photo source',
  'تعذر فتح المصدر': "Couldn't open the source",
  'الحرم المكي': 'Makkah',
  'الحرم المدني': 'Madinah',
  'المسجد النبوي': "The Prophet's Mosque",
  'أذان': 'Adhan',
  'ابتهال': 'Supplication',
  'بدون اسم': 'No name',
  'اختر بلدك': 'Choose your country',
  'اكتب نبذة قصيرة عنك من «تعديل البروفايل».': 'Add a short bio from "Edit profile".',
  'تعديل البروفايل': 'Edit profile',
  'مشاركة': 'Share',
  'أنا': 'Me',
  'تم النسخ': 'Copied',
  'أعجبتني': 'Liked',
  'الفيديوهات المحفوظة': 'Saved videos',
  'المقاطع التي حفظتها': 'Saved clips',
  'الإعدادات': 'Settings',
  'البلاغات والشكاوى': 'Reports',
  'مفيش بلاغات محفوظة.': 'No saved reports.',
  'تغيير الصورة': 'Change photo',
  'نبذة': 'Bio',
  'اكتب نبذة قصيرة عنك': 'Write a short bio',
  'السن': 'Age',
  'غير محدد': 'Not set',
  'السن والنوع مش بيتغيروا بعد التسجيل.': "Age and gender can't be changed after sign-up.",
  'حذف الحساب': 'Delete account',
  'هيتحذف حسابك وبياناتك نهائياً بعد 30 يوم.\n\nلو سجّلت دخول تاني خلال المدة دي، هيظهرلك خيار استعادة الحساب.\n\nبعد الـ30 يوم مفيش رجوع، ومش هتقدر تستعيد بياناتك.':
      "Your account and data are permanently deleted after 30 days.\n\nIf you sign in again during that time, you'll be offered the option to restore your account.\n\nAfter 30 days there's no going back, and your data can't be recovered.",
  'حذف حسابي': 'Delete my account',
  'عن التطبيق': 'About the app',
  'التلاوات من mp3quran.net، والأذان من ويكيميديا كومنز وأرشيف الإنترنت، والابتهالات من أرشيف الإنترنت:':
      'Recitations from mp3quran.net, adhan from Wikimedia Commons and the Internet Archive, supplications from the Internet Archive:',
  'التسجيلات هنا مستخدمة على أساس انتهاء مدة حمايتها. لأي صاحب حق يريد مراجعة أو إزالة تسجيل، راسلنا على ahmedghonim0007@gmail.com وسنتصرف فوراً.':
      "Recordings here are used on the basis that their protection has expired. Any rights holder who wants a recording reviewed or removed can email ahmedghonim0007@gmail.com and we'll act immediately.",
  'تمام': 'OK',
  'لم يُحدد': 'Not set',
  'البلد': 'Country',
  'المظهر': 'Appearance',
  'تسجيل الخروج': 'Sign out',
  'يُحذف نهائياً بعد 30 يوم': 'Permanently deleted after 30 days',
  'مقاطع جديدة': 'New clips',
  'بجهّز المقطع للمشاركة…': 'Preparing the clip to share…',
  'تعذر تجهيز المقطع، جرب تاني': "Couldn't prepare the clip, try again",
  'تعذر فتح قائمة المشاركة': "Couldn't open the share sheet",
  'الحفظ في الاستوديو متاح على تطبيق أندرويد': 'Saving to the gallery is available on Android',
  'بنزّل المقطع…': 'Downloading the clip…',
  'تعذر تنزيل المقطع، جرب تاني': "Couldn't download the clip, try again",
  'التطبيق محتاج إذن الحفظ في الاستوديو': 'The app needs permission to save to your gallery',
  'اتحفظ في استوديو الصور': 'Saved to your gallery',
  'تعذر الحفظ في الاستوديو': "Couldn't save to your gallery",
  'نسخ اللينك': 'Copy link',
  'تم نسخ اللينك': 'Link copied',
  'تنزيل في الاستوديو': 'Download to gallery',
  'إغلاق': 'Close',
  'المقطع مش راضي يفتح، بنجيب اللي بعده': "This clip won't open, moving to the next one",
  'إعجاب': 'Like',
  'تشغيل الصوت': 'Unmute',
  'كتم الصوت': 'Mute',
  'إزالة المقطع؟': 'Remove this clip?',
  'ستختفي من «الفيديوهات المحفوظة» وتُحذف نسخها من الجهاز. لا تتأثر بقية المقاطع.':
      'It will disappear from "Liked" and its copies will be deleted from your device. Other clips are not affected.',
  'سيختفي من «الفيديوهات المحفوظة» وتُحذف نسخته من الجهاز.':
      'It will disappear from "Liked" and its copy will be deleted from your device.',
  'تحديد الكل': 'Select all',
  'لا يوجد شيء بعد.\nاضغط علامة الحفظ على يسار أي مقطع ليظهر هنا.':
      'Nothing here yet.\nTap the save mark on the left of any clip to see it here.',
  'مقطع': 'clip',
  'تعذر التشغيل، تأكد من الاتصال': "Couldn't play, check your connection",
  'زمردي وذهبي': 'Emerald and gold',
  'كحلي وذهبي': 'Navy and gold',
  'ليلي هادئ': 'Calm night',
  'نسخ': 'Copy',
  'الموديل': 'Model',
  'الإذن': 'Permission',
  'آخر كلام': 'Last heard',
  'اختبار': 'Test',
  'بسمعك…': 'Hearing you…',
  'بيجهز…': 'Getting ready…',
  'مش سامع حاجة': 'Not hearing anything',
  'كلمة': 'word',
  'انتقل إلى آية': 'Go to a verse',
  'ليلي بنفسجي': 'Night violet',
  'فحمي ونحاسي': 'Charcoal and copper',
  'عاجي وأخضر': 'Ivory and green',
  'وردي فاتح': 'Soft pink',
  'فيروزي': 'Turquoise',
  'أبيض وأسود': 'Black and white',
  'الإصدار': 'Version',
  'اللغة': 'Language',
  'لغة واجهة التطبيق': 'App language',
  'دوّر على اللغة...': 'Search for a language…',
  'ابحث عن منشد': 'Search for a munshed',
  'ابحث عن مؤذن': 'Search for a muezzin',
  'ابحث في ابتهالات {n}': 'Search in the ibtihal of {n}',
  'ابحث في تلاوات {n}': 'Search in the recitations of {n}',
  'ابحث في أذان {n}': 'Search in the adhan of {n}',
  // Counted and named text. The braces are filled in by [tp], so a language
  // can put the number or the name wherever its grammar wants it.
  '{n} سنة': '{n} years',
  '{n} بلاغ محفوظ': '{n} saved reports',
  '{sub} · {n} أذان': '{sub} · {n} adhan',
  '{sub} · {n} ابتهال': '{sub} · {n} supplications',
  '{sub} · {n} تلاوة': '{sub} · {n} recitations',
  '{n} أذان': '{n} adhan',
  '{n} ملف على الجهاز': '{n} files on this device',
  '{n} مصاحف': '{n} mushafs',
  '{n} آية': 'Ayah {n}',
  'إزالة {n} مقاطع؟': 'Remove {n} clips?',
  'ابحث عن سورة': 'Search for a surah',
  'افتح سورة لعرض آياتها': 'Open a surah to see its ayahs',
  'بلاغات: {n}': 'Reports: {n}',
  'بيشتغل من غير نت': 'Plays without a connection',
  'تعذّر الدخول. جرّب تاني.\n({code})': 'Couldn\'t sign in. Try again.\n({code})',
  'تلاوات اتسمعت: {n}': 'Recitations listened: {n}',
  'حذف ({n})': 'Delete ({n})',
  'خروج من المصحف': 'Leave the mushaf',
  'رجوع': 'Back',
  'القارئ في كل القصص': 'Reciter for all stories',
  'الآية تُتلى بصوته في أي قصة، والحكاية تظل كما هي':
      'The ayah is recited in his voice in every story, and the story stays as it is',
  'قصص الأنبياء': 'Stories of the Prophets',
  'الأنبياء': 'Prophets',
  'لا توجد حلقات بعد': 'No episodes yet',
  'الترجمة': 'Translation',
  'عن الترجمة': 'About the translation',
  'المترجم': 'Translator',
  'الوضع': 'Mode',
  'نهاري': 'Light',
  'ليلي': 'Night',

  'الترجمة غير متاحة للغة التطبيق': 'Translation is not available for this app language',
  'الحواشي': 'Footnotes',
  'الناشر': 'Publisher',
  'الترجمة مش متاحة للغة دي بعد': 'A translation is not available for this language yet',
  'القراءة بالعربية من غير ترجمة': 'Reading in Arabic, with no translation',
  'المصدر': 'Source',
  'كأنك معهم': 'As if you were with them',
  'السيرة النبوية': 'The life of the Prophet',
  'الحلقات': 'Episodes',
  'الأقدم أولًا': 'Oldest first',
  'الأحدث أولًا': 'Newest first',
  'ابحث عن نبي…': 'Search for a prophet…',
  'متابعة الاستماع': 'Continue listening',
  '{n} حلقة': '{n} episodes',
  '{n} نبيًّا · من آدم إلى محمد ﷺ': '{n} prophets · from Adam to Muhammad ﷺ',
  'سِيَر الأنبياء كما جاءت في القرآن والسنة': 'The prophets\' stories as told in the Quran and Sunnah',
  'جاهزة': 'Ready',
  'قريبًا': 'Coming soon',
  'من سيدنا محمد ﷺ إلى آدم': 'From our Prophet Muhammad ﷺ back to Adam',
  'الحلقات الجاهزة: {n}': 'Episodes ready: {n}',
  'إشعارات: {p} · القناة: {c} · القادم: {n} · آخر إرسال: {l}':
      'Notifications: {p} · channel: {c} · next: {n} · last post: {l}',
  'البطارية: {b}': 'Battery: {b}',
  'مستثنى من التحسين': 'exempt',
  'تحت التحسين': 'optimised',
  'جرّب إشعار الآن': 'Send a test notification',
  'تسجيل كامل بصوت محمد جبريل': 'The full recording, in Muhammad Jibril\'s voice',
  'النصوص والعدادات تفضل زي ما هي': 'The texts and the counters stay as they are',
  'تسجيل كامل': 'Full recording',
  'اسمح بالإشعارات': 'Allow notifications',
  'اسمح بالمنبهات الدقيقة': 'Allow exact alarms',
  'شيل توفير الطاقة': 'Turn off battery optimisation',
  'متاح': 'Allowed',
  'مش متاح': 'Not allowed',
  'مرفوض': 'Refused',
  'تسجيل كامل بصوت': 'Full recording, recited by',
  'أذكار إضافية': 'Additional adhkar',
  'إشعار الصلاة القادمة': 'Next prayer notification',
  'الصلاة القادمة: {s}': 'Next prayer card: {s}',
  'جرّب إشعار الصلاة القادمة': 'Try the next-prayer card',
  'مجدول: {a} أذان · {r} تنبيه': 'Armed: {a} adhan · {r} reminders',
  'في شريط الإشعارات طول اليوم': 'In the notification shade all day',
  'أذكار المساء': 'Evening adhkar',
  'افتح إعدادات الإشعارات': 'Open notification settings',
  'سورة {name}': 'Surah {name}',
  'فهرس الأجزاء': 'Juz index',
  'فهرس السور': 'Surah index',
  'تعذّر الاتصال بالإنترنت': 'No internet connection',
  'لم نتمكّن من الوصول إلى خادم التحديث. حاول مرة أخرى عندما يعود الإنترنت.':
      'We could not reach the update server. Try again when the internet is back.',
  'حاول مرة أخرى': 'Try again',
  'سيتم فتح التطبيق بدون التحديث.': 'The app will open without the update.',
  'جارٍ تنزيل التحديث…': 'Downloading the update…',
  'تعذّر تنزيل التحديث': 'The update could not be downloaded',
  'تحديث جديد متاح': 'A new update is available',
  'تحديث مطلوب': 'Update required',
  'تحديث جديد جاهز': 'A new update is ready',
  'التاريخ على حسب مكانك': 'The date follows your place',
  'أذكار الصباح والمساء بصوت محمد جبريل:': 'Morning and evening adhkar in Muhammad Jibril\'s voice:',
  'سكون تطبيق مجاني، بلا إعلانات ولا اشتراكات.': 'Sakoun is a free app, with no ads and no subscriptions.',
  'المطوّر': 'Developer',
  'أحمد غنيم': 'Ahmed Ghonim',
  'القرآن الكريم': 'The Quran',
  'النص بالرسم العثماني من Quran.com — مؤسسة القرآن.': 'The Uthmani text is from Quran.com (Quran Foundation).',
  'التلاوات من mp3quran.net، وأذان الحرم من quranicaudio.com.': 'Recitations from mp3quran.net; the Haram adhan from quranicaudio.com.',
  'الأذكار': 'Adhkar',
  'حصن المسلم من أذكار الكتاب والسنة — سعيد بن علي بن وهف القحطاني.': 'Hisn al-Muslim (Fortress of the Muslim) — Said bin Ali bin Wahf al-Qahtani.',
  'النصوص من صحيح البخاري وصحيح مسلم وسنن أبي داود وجامع الترمذي وسنن ابن ماجه وسنن النسائي والقرآن الكريم.': 'Texts from Sahih al-Bukhari, Sahih Muslim, Sunan Abi Dawud, Jami at-Tirmidhi, Sunan Ibn Majah, Sunan an-Nasa\'i and the Quran.',
  'أذكار الصباح والمساء بصوت محمد جبريل، من أرشيف الإنترنت.': 'Morning and evening adhkar in Muhammad Jibril\'s voice, from the Internet Archive.',
  'صوت حصن المسلم: ملفات أُعدّت لهذا التطبيق.': 'Hisn al-Muslim audio: files prepared for this app.',
  'الأذان والابتهالات': 'Adhan and Ibtihalat',
  'من ويكيميديا كومنز وأرشيف الإنترنت.': 'From Wikimedia Commons and the Internet Archive.',
  'الخطوط': 'Fonts',
  'نص المصحف بالرسم العثماني من مشروع تنزيل (tanzil.net)، رخصة CC BY 3.0، منشور كما هو.': 'The Quran text is the Uthmani text of the Tanzil project (tanzil.net), under CC BY 3.0, shipped as it is.',
  'تقسيم الصفحات والأسطر لمصحف المدينة (604 صفحات) من Quran.com API.': 'The page and line division of the Madinah mushaf (604 pages) is from the Quran.com API.',
  'ترجمات المعاني': 'Translations of the meanings',
  'باب': 'chapters',
  'دوّر على باب...': 'Search a chapter...',
  'الفضل': 'Reward',
  'التخريج': 'Reference',
  'من QuranEnc.com، وكل ترجمة منشورة كما هي مع ذكر ناشرها ونسختها:': 'From QuranEnc.com; each translation is shipped as it is, with its publisher and version:',
  'خط Amiri Quran وخط Qahiri برخصة SIL Open Font License 1.1.': 'The Amiri Quran and Qahiri fonts are under the SIL Open Font License 1.1.',
  'خطا KFGQPC من مجمع الملك فهد لطباعة المصحف الشريف، منشوران كما هما بشروطهما.': 'The two KFGQPC fonts are from the King Fahd Complex for the Printing of the Holy Quran, shipped as they are under their terms.',
  'Cairo وAmiri وQahiri برخصة SIL Open Font License، وخطوط مجمع الملك فهد لطباعة المصحف الشريف.': 'Cairo, Amiri and Qahiri under the SIL Open Font License, and the King Fahd Complex for the Printing of the Holy Quran fonts.',
  'عشان التاريخ الهجري يبقى صح لمكانك، سكون محتاج يعرف بلدك من موقعك. ولو مش مسموح، بنستخدم بلدك اللي في بروفايلك.':
      'So the Hijri date is right for where you are, Sakoun needs your country from your location. If you do not allow it, we use the country in your profile.',
  'مش دلوقتي': 'Not now',
  'حجم التحديث': 'Update size',
  'ده حجم التحديث بس — مش البرنامج كامل.': 'That is the update size only, not the whole app.',
  'اضغط للتحديث': 'Tap to update',
  'قم بتحديث التطبيق': 'Please update the app',
  'الرواية دي مش متاحة دلوقتي. جرّب تاني بعد شوية.': 'This narration is not available right now. Try again shortly.',
  'حدّث دلوقتي': 'Update now',
  'التحديث بيتثبت فوق نسختك، وكل حاجتك بتفضل زي ما هي.': 'The update installs over your copy and keeps everything you have.',
  'التطبيق فاتح عادي، والتحديث لما النت يرجع.': 'The app opens normally; the update can wait for the network.',
  'ابحث عن آية': 'Search for an ayah',
  'اكتب كلمة من الآية': 'Type a word from the ayah',
  'اكتب حرفين على الأقل': 'Type at least two letters',
  'لا توجد نتائج مطابقة': 'No matching results',
  'آية {n}': 'Ayah {n}',
  'القراءات العشر': 'The ten recitations',
  '{n} قارئ': '{n} reciters',
  'دوّر على قارئ': 'Find a reciter',
  '{n} سورة': '{n} surahs',
  'الملف مش متاح': 'This file is not available',
  'تعذّر الاتصال بالسيرفر. حاول مرة أخرى.': 'Could not reach the server. Try again.',
  '{n} نتيجة': '{n} results',
  'لا نتائج': 'No matches',
  'كمّل التنزيل': 'Finish the download',
  'هيتحذف نهائياً يوم {d}.\n\nتحب تستعيده؟': 'Permanently deleted on {d}.\n\nDo you want to restore it?',
  '• {name} — {n} أذان، {url}': '• {name} — {n} adhan, {url}',
  '• {name} — {n} ابتهال، {url}': '• {name} — {n} supplications, {url}',
  'ص': 'AM',
  'م': 'PM',
  'خدمة الموقع في الجهاز مقفولة': 'Location services are off on this device',
  'من غير السماح بالموقع لازم تختار المدينة يدويًا': 'Without location permission you have to pick the city manually',
  'موقعي الحالي': 'My current location',
  'تعذر تحديد الموقع، جرّب تاني أو اختار مدينة يدويًا': 'Could not find your location. Try again or pick a city manually',
  'مواقيت الصلاة': 'Prayer times',
  'الصلاة القادمة': 'Next prayer',
  'منين نجيب المواقيت؟': 'Where should the times come from?',
  'تلقائي': 'Automatic',
  'نحدد مكانك من الموقع ونجيب المواقيت لوحدنا': 'We locate you and work out the times',
  'يدوي': 'Manual',
  'تختار البلد والمدينة بنفسك، ونحفظهالك': 'You pick the country and city, and we keep it',
  'المواقيت بتتحسب على الجهاز، فبتشتغل من غير إنترنت بعد ما تحدد المكان.': 'The times are worked out on the device, so they work offline once the place is set.',
  'غدًا': 'Tomorrow',
  'باقي': 'Left',
  'طريقة الحساب': 'Calculation method',
  'اختيار المدينة': 'Choose a city',
  'ابحث عن مدينة': 'Search for a city',
  'نحدد مكانك من الموقع': 'We locate you',
  'تختار البلد والمدينة': 'You pick the country and city',
  'المذهب': 'Madhab',
  'شافعي': 'Shafi\'i',
  'حنفي': 'Hanafi',
  'الفجر': 'Fajr',
  'الشروق': 'Sunrise',
  'الظهر': 'Dhuhr',
  'العصر': 'Asr',
  'المغرب': 'Maghrib',
  'العشاء': 'Isha',
  'رابطة العالم الإسلامي': 'Muslim World League',
  'باكستان والهند': 'Pakistan and India',
  'أمريكا الشمالية': 'North America',
  'دول الخليج': 'Gulf countries',
  'تركيا': 'Turkey',
  'المملكة المغربية': 'Morocco',
  'الجزائر': 'Algeria',
  'تونس': 'Tunisia',
  'لجنة رؤية الهلال': 'Moonsighting Committee',
};
