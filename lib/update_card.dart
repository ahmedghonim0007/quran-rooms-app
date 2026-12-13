import 'package:flutter/material.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop;
import 'theme.dart';

/// What the update card is doing right now.
enum UpdateStage { available, downloading, failed }

/// «1.4 ميجا» / «820 كيلو» from a byte count.
String sizeText(int bytes) {
  if (bytes >= 1024 * 1024) {
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} ${t('ميجا')}';
  }
  return '${(bytes / 1024).round()} ${t('كيلو')}';
}

/// The card that tells him a new version is out: what it is, how big the
/// download is, what is new in it, and the one button that starts it.
///
/// The size is real — it comes from the update file the site publishes, so it
/// is known before anything is downloaded. The bar is real too: it moves on the
/// bytes that actually arrived, and the line under it counts them.
class UpdateCard extends StatelessWidget {
  const UpdateCard({
    super.key,
    required this.version,
    required this.totalBytes,
    required this.notes,
    this.stage = UpdateStage.available,
    this.offline = false,
    this.notice,
    this.receivedBytes = 0,
    this.onUpdate,
    this.onRetry,
  });

  final String version;
  final int totalBytes;
  final List<String> notes;
  final UpdateStage stage;
  final bool offline;

  /// A line that appears under the button a few seconds after the offline
  /// screen shows, so he is never left wondering whether the app will open.
  final String? notice;
  final int receivedBytes;
  final VoidCallback? onUpdate;
  final VoidCallback? onRetry;

  /// A flat gold button: inside the card a shadow would spill past its edge.
  Widget _button(Pal p, String label, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: [
              Color.lerp(p.accent, Colors.white, .34)!,
              p.accent,
              Color.lerp(p.accent, Colors.black, .14)!,
            ]),
          ),
          child: Text(label,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.onAccent)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: p.raised,
        border: Border.all(color: p.line(.10)),
        boxShadow: p.dark ? [BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: 30, offset: const Offset(0, 12))] : null,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Image.asset('assets/app_icon.png', width: 44, height: 44, filterQuality: FilterQuality.high),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(offline ? t('تعذّر الاتصال بالإنترنت') : tp('إصدار {v}', <String, String>{'v': version}),
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
          ),
        ]),
        if (offline) ...[
          const SizedBox(height: 14),
          Text(t('لم نتمكّن من الوصول إلى خادم التحديث. حاول مرة أخرى عندما يعود الإنترنت.'),
              style: TextStyle(fontSize: 12.5, height: 1.8, color: p.text2)),
          const SizedBox(height: 16),
          Container(height: 1, color: p.line(.08)),
          const SizedBox(height: 14),
          _button(p, t('حاول مرة أخرى'), onRetry),
          if (notice != null) ...[
            const SizedBox(height: 12),
            Text(notice!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, height: 1.6, fontWeight: FontWeight.w600, color: p.accent)),
          ],
        ] else ...[
        const SizedBox(height: 16),
        Row(children: [
          Icon(Icons.sd_storage_rounded, size: 14, color: p.text2),
          const SizedBox(width: 6),
          Text(tp('حجم التحديث: {size}', <String, String>{'size': sizeText(totalBytes)}),
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.text2)),
        ]),
        const SizedBox(height: 16),
        Text(t('الجديد في هذا الإصدار'),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.dim)),
        const SizedBox(height: 8),
        for (final n in notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(n,
                    style: TextStyle(fontSize: 12.5, height: 1.7, color: p.text2)),
              ),
            ]),
          ),
        const SizedBox(height: 14),
        Container(height: 1, color: p.line(.08)),
        const SizedBox(height: 14),
        if (stage == UpdateStage.available) ...[
          _button(p, t('تحديث'), onUpdate),
        ] else if (stage == UpdateStage.downloading) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: totalBytes > 0 ? (receivedBytes / totalBytes).clamp(0.0, 1.0) : null,
              minHeight: 9,
              backgroundColor: p.tint(.14),
              valueColor: AlwaysStoppedAnimation<Color>(p.accent),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: Text(t('جارٍ تنزيل التحديث…'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.text2)),
            ),
            Text(
              tp('{done} من {total}', <String, String>{
                'done': sizeText(receivedBytes),
                'total': sizeText(totalBytes),
              }),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.accent),
            ),
          ]),
        ] else ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: p.tint(.10),
            ),
            child: Row(children: [
              Icon(Icons.wifi_off_rounded, size: 15, color: p.text2),
              const SizedBox(width: 8),
              Expanded(
                child: Text(t('تعذّر تنزيل التحديث'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.text2)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          _button(p, t('حاول مرة أخرى'), onRetry),
        ],
        ],
      ]),
    );
  }
}

/// The whole screen he lands on while the update is required: the app behind it
/// stays dimmed and out of reach until the update finishes. The offline card
/// uses the same gate, but it lets him in after a few seconds with a line
/// saying so.
class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key, required this.card, this.caption = 'تحديث جديد متاح'});

  final Widget card;

  /// The line above the card. Nothing is mandatory any more - the home page is
  /// already open behind it - so the line only says what it is.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (caption != null) ...[
                  Text(t(caption!),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text2)),
                  const SizedBox(height: 14),
                ],
                card,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
