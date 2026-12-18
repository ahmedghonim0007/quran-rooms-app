import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/hadith.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _loadFonts() async {
  for (final f in [
    ['Cairo', 'assets/fonts/Amiri-Regular.ttf'],
    ['AmiriText', 'assets/fonts/Amiri-Regular.ttf'],
    ['AmiriQuran', 'assets/fonts/AmiriQuran.ttf'],
  ]) {
    final l = FontLoader(f[0]);
    l.addFont(rootBundle.load(f[1]));
    await l.load();
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
  });
  testWidgets('hadith detail draws the example', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 900));
    const book = HadithBook('nawawi', 'الأربعون النووية', 'للإمام يحيى بن شرف النووي', 'nawawi', Color(0xFF8A6A2A));
    const h = Hadith(
      1,
      'الأربعون النووية',
      null,
      'عَنْ أَمِيرِ الْمُؤْمِنِينَ أَبِي حَفْصٍ عُمَرَ بْنِ الْخَطَّابِ رَضِيَ اللهُ عَنْهُ قَالَ: سَمِعْتُ رَسُولَ اللَّهِ صلى الله عليه وسلم يَقُولُ: "إنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امْرِئٍ مَا نَوَى".',
      explain: 'كل عمل بتحسبه ربنا على النية اللي جوه القلب قبل ما تعمله. لو عملت حاجة عشان الناس تشوفك، مش هيبقى لك أجر عليها، ولو عملتها عشان ربنا بس، ربنا يقبلها ويجازيك عليها.',
      example: 'زي واحد بيذاكر عشان يفرح مامته وباباه بس، لو مامته ما شافتهوش وهو بيذاكر يبقى تعب على الفاضي. اللي بيذاكر عشان ربنا، ربنا شايفه حتى لو محدش شافه.',
    );
    await tester.pumpWidget(MaterialApp(theme: buildTheme(kPalettes[0]).copyWith(textTheme: buildTheme(kPalettes[0]).textTheme.apply(fontFamily: 'AmiriText')), home: const HadithPage(book: book, hadith: h)));
    await tester.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(HadithPage),
      matchesGoldenFile('goldens/hadith_example.png'),
    );
  });
}
