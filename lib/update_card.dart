import 'package:flutter/material.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop;
import 'theme.dart';

/// A render harness hands in the app icon already decoded, so a screenshot shows
/// the picture the phone will show instead of an empty box.
ImageProvider? Function()? appIconHook;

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
    this.patchBytes = 0,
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

  /// What this phone will actually download: the patch from the version it is
  /// running. The whole file is only for a first install.
  final int patchBytes;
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
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: p.raised,
        border: Border.all(color: p.line(.12)),
        boxShadow: p.dark
            ? [BoxShadow(color: Colors.black.withValues(alpha: .34), blurRadius: 34, offset: const Offset(0, 16))]
            : [BoxShadow(color: Colors.black.withValues(alpha: .10), blurRadius: 26, offset: const Offset(0, 12))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        // A band of colour across the top: this is a notice that matters, not a
        // dialog with a line of text over it.
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: AlignmentDirectional.topStart,
              end: AlignmentDirectional.bottomEnd,
              colors: [
                Color.lerp(p.accent, p.raised, .62)!,
                Color.lerp(p.accent, p.raised, .86)!,
              ],
            ),
          ),
          child: Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: p.dark ? Colors.black.withValues(alpha: .22) : Colors.white.withValues(alpha: .5),
              ),
              padding: const EdgeInsets.all(5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image(
                  image: appIconHook?.call() ?? const AssetImage('assets/app_icon.png'),
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.high,
                ),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: p.accent,
                  ),
                  child: Text(offline ? t('تعذّر الاتصال بالإنترنت') : t('تحديث مطلوب'),
                      style: TextStyle(
                          fontSize: 10, fontWeight: FontWeight.w800, color: p.onAccent, height: 1.5)),
                ),
                const SizedBox(height: 7),
                Text(offline ? t('تعذّر الاتصال بالإنترنت') : t('تحديث جديد جاهز'),
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.25, color: p.text)),
                const SizedBox(height: 4),
                Text(
                    offline
                        ? t('لم نتمكّن من الوصول إلى خادم التحديث. حاول مرة أخرى عندما يعود الإنترنت.')
                        : tp('إصدار {v}', <String, String>{'v': version}),
                    style: TextStyle(fontSize: 11.5, height: 1.6, color: p.text2)),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            if (!offline) ...[
              Row(children: [
                Icon(Icons.auto_awesome_rounded, size: 14, color: p.accent),
                const SizedBox(width: 6),
                Text(t('الجديد في هذا الإصدار'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.dim)),
              ]),
              const SizedBox(height: 10),
              for (final n in notes)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(Icons.check_circle_rounded, size: 15, color: p.accent),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(n, style: TextStyle(fontSize: 12.5, height: 1.65, color: p.text2)),
                    ),
                  ]),
                ),
              if (patchBytes > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: p.tint(.10),
                    border: Border.all(color: p.line(.10)),
                  ),
                  child: Row(children: [
                    Icon(Icons.download_rounded, size: 15, color: p.accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(t('حجم التحديث'),
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.text2)),
                    ),
                    Text(sizeText(patchBytes),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.accent)),
                  ]),
                ),
                const SizedBox(height: 4),
                Text(t('ده حجم التحديث بس — مش البرنامج كامل.'),
                    style: TextStyle(fontSize: 10.5, height: 1.6, color: p.dim)),
              ],
              const SizedBox(height: 10),
            ],
            if (stage == UpdateStage.available) ...[
              _button(p, offline ? t('حاول مرة أخرى') : t('اضغط للتحديث'), offline ? onRetry : onUpdate),
              const SizedBox(height: 10),
              Text(offline ? t('التطبيق فاتح عادي، والتحديث لما النت يرجع.') : t('التحديث بيتثبت فوق نسختك، وكل حاجتك بتفضل زي ما هي.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, height: 1.6, color: p.dim)),
              if (notice != null) ...[
                const SizedBox(height: 10),
                Text(notice!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, height: 1.6, fontWeight: FontWeight.w600, color: p.accent)),
              ],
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
                  totalBytes > 0 ? '${(receivedBytes * 100 / totalBytes).clamp(0, 100).round()}%' : '',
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
          ]),
        ),
      ]),
    );
  }
}

/// The whole screen he lands on while the update is required: the app behind it
/// stays dimmed and out of reach until the update finishes. The offline card
/// uses the same gate, but it lets him in after a few seconds with a line
/// saying so.
class UpdateGate extends StatelessWidget {
  /// No caption by default: the card carries its own heading now, and a line
  /// above it would say the same thing twice.
  const UpdateGate({super.key, required this.card, this.caption});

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
