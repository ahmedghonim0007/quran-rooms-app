import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'i18n.dart';
import 'theme.dart';

/// الـ+ اللي في نص الشريط: الطريقتين اللي يقدر يضيف بيهم فيديو للريلز، ومفيش
/// حاجة تانية. بترجّع المكان اللي اختاره، واللي نداءها هو اللي يفتح الكاميرا
/// أو المعرض.
Future<ImageSource?> showAddVideoSheet(BuildContext context) =>
    showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .42),
      isScrollControlled: true,
      builder: (_) => const AddVideoSheet(),
    );

class AddVideoSheet extends StatelessWidget {
  const AddVideoSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Container(
        margin: const EdgeInsets.all(10),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: p.line(.10)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: p.line(.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              t('إضافة فيديو'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: p.text,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              t('الفيديو ينزل في الريلز، ويظهر في صفحتك.'),
              style: TextStyle(fontSize: 12, color: p.dim),
            ),
            const SizedBox(height: 14),
            _Option(
              icon: Icons.videocam_rounded,
              title: t('سجّل فيديو'),
              sub: t('بكاميرا الموبايل، لحد دقيقة'),
              onTap: () => Navigator.of(context).pop(ImageSource.camera),
              p: p,
            ),
            const SizedBox(height: 10),
            _Option(
              icon: Icons.photo_library_rounded,
              title: t('اختار من المعرض'),
              sub: t('فيديو موجود على تليفونك'),
              onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              p: p,
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.icon,
    required this.title,
    required this.sub,
    required this.onTap,
    required this.p,
  });

  final IconData icon;
  final String title;
  final String sub;
  final VoidCallback onTap;
  final Pal p;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(18),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line(.10)),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, size: 22, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(sub, style: TextStyle(fontSize: 11.5, color: p.dim)),
              ],
            ),
          ),
          Icon(Icons.chevron_left_rounded, size: 20, color: p.dim),
        ],
      ),
    ),
  );
}
