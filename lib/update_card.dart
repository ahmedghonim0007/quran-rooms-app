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
    this.receivedBytes = 0,
    this.onUpdate,
    this.onRetry,
    this.onSkip,
  });

  final String version;
  final int totalBytes;
  final List<String> notes;
  final UpdateStage stage;
  final int receivedBytes;
  final VoidCallback? onUpdate;
  final VoidCallback? onRetry;
  final VoidCallback? onSkip;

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
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.tint(.16),
              border: Border.all(color: p.tint(.45), width: 1.2),
            ),
            child: Icon(Icons.system_update_rounded, size: 20, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('تحديث جديد'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(height: 3),
              Text(tp('إصدار {v}', <String, String>{'v': version}),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.accent)),
            ]),
          ),
        ]),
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
          const SizedBox(height: 12),
          Text(t('بعد ما يخلص هتفتح شاشة التثبيت مرة واحدة'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10.5, color: p.dim)),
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
              child: Text(t('بننزّل التحديث…'),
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
                child: Text(t('التحديث مش راضي ينزل'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.text2)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          _button(p, t('حاول تاني'), onRetry),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onSkip,
            child: Text(t('كمّل على النسخة الحالية'),
                style: TextStyle(fontSize: 11.5, color: p.dim)),
          ),
        ],
      ]),
    );
  }
}

/// The whole screen he lands on while the update is required: the app behind it
/// stays dimmed and out of reach until the update finishes — or until the
/// download fails, when he is let in rather than locked out of his own app.
class UpdateGate extends StatelessWidget {
  const UpdateGate({super.key, required this.card, this.onSkip});

  final Widget card;
  final VoidCallback? onSkip;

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
                Text(t('فيه تحديث لازم تنزّله قبل ما تكمّل'),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text2)),
                const SizedBox(height: 14),
                card,
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
