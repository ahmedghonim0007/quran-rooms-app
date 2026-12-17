import 'package:flutter/material.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop, IconBox, countryWithFlag;
import 'theme.dart';

/// The leaderboard is built but not live: he wants to see the shape before real
/// players sit in it, so it stays shut until the flag opens, and the way in
/// meanwhile is the design preview, which is filled with sample rows and says so
/// on the screen.
const bool kLeaderboardOpen = false;

/// One line of the board. Sample rows until the flag opens.
class BoardRow {
  const BoardRow(this.name, this.country, this.score);
  final String name;
  final String country;
  final int score;
}

const Color kGoldMedal = Color(0xFFF0CB6C);
const Color kSilverMedal = Color(0xFFC9CDD4);
const Color kBronzeMedal = Color(0xFFC58A5A);

/// Fifty sample players: the three on the podium and the forty-seven rows under
/// them. The design preview shows all fifty so the scroll is real.
List<BoardRow> sampleBoard() {
  const names = <String>[
    'أحمد م.', 'سارة ع.', 'يوسف ح.', 'مريم ط.', 'عبد الله ك.', 'نور ص.',
    'خالد ر.', 'فاطمة س.', 'محمد أ.', 'هبة ن.', 'إبراهيم ف.', 'آية ج.',
    'عمر ب.', 'زينب ل.', 'مصطفى و.', 'رقية د.', 'طارق م.', 'سلمى ي.',
    'حسن ع.', 'دعاء ق.', 'كريم ش.', 'أمينة ه.', 'سامي ر.', 'ليلى ت.',
    'ياسين ع.', 'شيماء ب.', 'أنس ك.', 'هدى م.', 'زياد ف.', 'ملك س.',
    'باسم ط.', 'جنى أ.', 'رامي ن.', 'سندس ح.', 'وليد ص.', 'فرح د.',
    'نادر ع.', 'إيمان و.', 'سيف ر.', 'لمى ج.', 'عادل م.', 'بسمة ل.',
    'حمزة ق.', 'رشا ب.', 'تامر س.', 'غادة ن.', 'عمرو ي.', 'نسرين ف.',
    'شادي ع.', 'سمر ح.',
  ];
  const countries = <String>[
    'مصر', 'السعودية', 'المغرب', 'الجزائر', 'الأردن', 'تونس', 'الإمارات',
    'الكويت', 'قطر', 'تركيا', 'ماليزيا', 'إندونيسيا', 'نيجيريا', 'باكستان',
    'العراق', 'سوريا', 'فلسطين', 'السودان', 'ليبيا', 'عُمان', 'البحرين',
  ];
  final out = <BoardRow>[];
  for (int i = 0; i < names.length; i++) {
    out.add(BoardRow(names[i], countries[i % countries.length], 9000 - i * 143));
  }
  return out;
}

class LeaderboardPage extends StatefulWidget {
  const LeaderboardPage({super.key, this.preview = false});

  /// Opens straight into the design preview.
  final bool preview;

  @override
  State<LeaderboardPage> createState() => _LeaderboardPageState();
}

class _LeaderboardPageState extends State<LeaderboardPage> {
  late bool _preview = widget.preview || kLeaderboardOpen;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final rows = _preview ? sampleBoard() : const <BoardRow>[];
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                IconBox(icon: Icons.arrow_forward_rounded, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(t('الصدارة'),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
                ),
                if (kLeaderboardOpen && _preview)
                  _chip(p, t('الصدارة الحقيقية'), () => setState(() => _preview = false)),
              ]),
            ),
            if (_preview && !kLeaderboardOpen) _PreviewBanner(p: p),
            Expanded(
              child: _preview
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 28),
                      children: [
                        _Podium(rows: rows.take(3).toList()),
                        const SizedBox(height: 18),
                        for (int i = 3; i < rows.length; i++) _Line(rank: i + 1, row: rows[i]),
                      ],
                    )
                  : _Locked(p: p, onPreview: () => setState(() => _preview = true)),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _chip(Pal p, String label, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: p.line(.16)),
          ),
          child: Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.text2)),
        ),
      );
}

class _PreviewBanner extends StatelessWidget {
  const _PreviewBanner({required this.p});
  final Pal p;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: kGoldMedal.withValues(alpha: .12),
        border: Border.all(color: kGoldMedal.withValues(alpha: .45)),
      ),
      child: Row(children: [
        const Icon(Icons.visibility_outlined, size: 16, color: kGoldMedal),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            t('معاينة تصميم — الأسماء أسماء تجريبية مش لاعبيين حقيقيين'),
            style: TextStyle(fontSize: 11.5, height: 1.5, fontWeight: FontWeight.w700, color: p.text),
          ),
        ),
      ]),
    );
  }
}

class _Locked extends StatelessWidget {
  const _Locked({required this.p, required this.onPreview});
  final Pal p;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final gold = p.gold?.first ?? kGoldMedal;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 34),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.lock_outline_rounded, size: 42, color: gold),
          const SizedBox(height: 16),
          Text(t('الصدارة لسه مقفولة'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 8),
          Text(
            t('بتتفتح لما يبقى فيه لاعبين حقيقيين. تقدر تشوف شكلها من دلوقتي من غير ما تفتحها للناس.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, height: 1.8, color: p.text2),
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: onPreview,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: p.line(.18)),
              ),
              child: Text(t('معاينة تصميم'),
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
            ),
          ),
        ]),
      ),
    );
  }
}

/// First place in the middle and the biggest, second on the left, third on the
/// right, each on its own medal colour.
class _Podium extends StatelessWidget {
  const _Podium({required this.rows});
  final List<BoardRow> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.length < 3) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(child: _Step(row: rows[2], rank: 3, medal: kBronzeMedal, size: 62, lift: 0)),
        Expanded(child: _Step(row: rows[0], rank: 1, medal: kGoldMedal, size: 82, lift: 22, crown: true)),
        Expanded(child: _Step(row: rows[1], rank: 2, medal: kSilverMedal, size: 62, lift: 0)),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.row,
    required this.rank,
    required this.medal,
    required this.size,
    required this.lift,
    this.crown = false,
  });

  final BoardRow row;
  final int rank;
  final Color medal;
  final double size;
  final double lift;
  final bool crown;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: EdgeInsets.only(bottom: lift),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: 24,
          child: crown
              ? const CustomPaint(size: Size(26, 18), painter: _CrownPainter())
              : null,
        ),
        _Face(name: row.name, size: size, ring: medal),
        const SizedBox(height: 8),
        Text(row.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: crown ? 13 : 11.5, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: countryWithFlag(row.country, p, fontSize: 10, height: 9, weight: FontWeight.w600, color: p.dim),
        ),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: medal.withValues(alpha: .16),
            border: Border.all(color: medal.withValues(alpha: .55)),
          ),
          child: Text(_ar(row.score),
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: p.text)),
        ),
      ]),
    );
  }
}

/// A player's picture. There is no photo yet, so the disc wears the first
/// letter of the name; the ring is the medal.
class _Face extends StatelessWidget {
  const _Face({required this.name, required this.size, required this.ring});
  final String name;
  final double size;
  final Color ring;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(p.text.withValues(alpha: .10), p.bg),
            Color.alphaBlend(p.text.withValues(alpha: .03), p.bg),
          ],
        ),
        border: Border.all(color: ring, width: 2),
      ),
      child: Text(
        name.isEmpty ? '؟' : name.characters.first,
        style: TextStyle(fontSize: size * .38, fontWeight: FontWeight.w900, color: p.text2),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.rank, required this.row});
  final int rank;
  final BoardRow row;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: Color.alphaBlend(p.text.withValues(alpha: .035), p.bg),
        border: Border.all(color: p.line(.08)),
      ),
      child: Row(children: [
        SizedBox(
          width: 26,
          // The rank is written in the same Arabic-Indic digits as every
          // score beside it; Latin digits there read as a foreign number.
          child: Text(_ar(rank),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: p.dim)),
        ),
        _Face(name: row.name, size: 38, ring: p.line(.20)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(row.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
            countryWithFlag(row.country, p, fontSize: 10, height: 9, weight: FontWeight.w600, color: p.dim),
          ]),
        ),
        Text(_ar(row.score),
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: p.text2)),
      ]),
    );
  }
}

/// The crown over first place: three points and a band, drawn rather than
/// borrowed from an icon set, so it reads as a crown and not as a medal.
class _CrownPainter extends CustomPainter {
  const _CrownPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final body = Path()
      ..moveTo(0, h * .78)
      ..lineTo(w * .06, h * .18)
      ..lineTo(w * .30, h * .52)
      ..lineTo(w * .50, h * .06)
      ..lineTo(w * .70, h * .52)
      ..lineTo(w * .94, h * .18)
      ..lineTo(w, h * .78)
      ..close();
    canvas.drawPath(body, Paint()..color = kGoldMedal);
    final band = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * .04, h * .84, w * .92, h * .16),
      Radius.circular(h * .06),
    );
    canvas.drawRRect(band, Paint()..color = const Color(0xFFD9A331));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
