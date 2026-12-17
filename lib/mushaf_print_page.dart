/// اختيار الطبعة: the prints of the mushaf the app can show, and the download
/// for each one.
///
/// A print downloads itself as it is read; the button here takes the whole
/// print down at once for someone who reads without a connection. Nothing is
/// lifted from another app: every page is the King Fahd Complex's own digital
/// mushaf, published by the Complex for use in software.
library;

import 'dart:convert';

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'mushaf_images_page.dart';
import 'mushaf_pages.dart';
import 'mushaf_print.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// What one print's download is doing right now.
class PrintJob {
  const PrintJob({
    required this.done,
    required this.total,
    required this.running,
    this.bytes = 0,
  });

  final int done;
  final int total;
  final bool running;
  final int bytes;
}

/// The download of a whole print, kept in one place so it carries on when the
/// screen that started it is closed.
class MushafDownloader {
  MushafDownloader._();

  static final MushafDownloader one = MushafDownloader._();

  final ValueNotifier<Map<String, PrintJob>> jobs =
      ValueNotifier<Map<String, PrintJob>>(<String, PrintJob>{});

  final Map<String, bool> _stop = <String, bool>{};

  bool running(MushafPrint print) => jobs.value[print.key]?.running ?? false;

  void cancel(MushafPrint print) {
    _stop[print.key] = true;
    final job = jobs.value[print.key];
    if (job != null) _put(print, PrintJob(done: job.done, total: job.total, running: false, bytes: job.bytes));
  }

  void _put(MushafPrint print, PrintJob job) {
    final next = Map<String, PrintJob>.from(jobs.value);
    next[print.key] = job;
    jobs.value = next;
  }

  Future<void> start(MushafPrint print, MushafPageStore store) async {
    if (running(print)) return;
    _stop[print.key] = false;
    var done = 0;
    var bytes = 0;
    _put(print, PrintJob(done: 0, total: kPageCount, running: true));
    for (var p = 1; p <= kPageCount; p++) {
      if (_stop[print.key] == true) break;
      if (print.vector) {
        final text = await store.svgFor(p, print);
        if (text != null) {
          done += 1;
          bytes += utf8.encode(text).length;
        }
      } else {
        final page = await store.page(p, print, night: false);
        if (page != null) {
          done += 1;
          bytes += page.length;
        }
      }
      if (p % 2 == 0 || p == kPageCount) {
        _put(print, PrintJob(done: done, total: kPageCount, running: true, bytes: bytes));
      }
    }
    _put(print, PrintJob(done: done, total: kPageCount, running: false, bytes: bytes));
  }
}

class MushafPrintPage extends StatefulWidget {
  const MushafPrintPage({
    super.key,
    required this.active,
    required this.store,
  });

  final MushafPrint active;
  final MushafPageStore store;

  @override
  State<MushafPrintPage> createState() => _MushafPrintPageState();
}

class _MushafPrintPageState extends State<MushafPrintPage> {
  final Map<String, ({int pages, int bytes})> _have =
      <String, ({int pages, int bytes})>{};

  @override
  void initState() {
    super.initState();
    MushafDownloader.one.jobs.addListener(_tick);
    for (final print in kMushafPrints) {
      widget.store.have(print).then((v) {
        if (!mounted) return;
        setState(() => _have[print.key] = v);
      });
    }
  }

  @override
  void dispose() {
    MushafDownloader.one.jobs.removeListener(_tick);
    super.dispose();
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  String _size(int bytes) {
    if (bytes <= 0) return '';
    final mb = bytes / (1024 * 1024);
    if (mb < 1) return '${arDigits((bytes / 1024).round())} كيلو';
    return '${arDigits(mb.round())} ميجا';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 8, 2),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: Icon(Icons.arrow_back_rounded, color: p.icon),
                    tooltip: t('رجوع'),
                    visualDensity: VisualDensity.compact,
                  ),
                  Expanded(
                    child: Text(
                      t('الطبعات'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(18, 2, 18, 10),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  t('اختار الطبعة اللي بتقرا بيها. كل طبعة بتنزل لوحدها وقت ما تقرأ.'),
                  style: TextStyle(fontSize: 12, height: 1.5, color: p.text2),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
                children: [
                  for (final print in kMushafPrints) _row(print, p),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }


  /// The download line under a print: one tap to take the whole print, the
  /// progress while it runs, and what it takes once it is on the phone.
  Widget _downloadLine(
    MushafPrint print,
    Pal p,
    PrintJob? job,
    ({int pages, int bytes})? have,
    bool full,
  ) {
    if (job != null && job.running) {
      return Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: job.total == 0 ? null : job.done / job.total,
                minHeight: 4,
                backgroundColor: p.line(.08),
                valueColor: AlwaysStoppedAnimation<Color>(p.accent),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            tp('{n} من {t}', <String, String>{
              'n': arDigits(job.done),
              't': arDigits(job.total),
            }),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: p.text2,
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => MushafDownloader.one.cancel(print),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                t('وقف'),
                style: TextStyle(fontSize: 11.5, color: p.text2),
              ),
            ),
          ),
        ],
      );
    }
    // A size that was never recorded leaves the label without the dot and the
    // empty space after it.
    final size = _size(have?.bytes ?? 0);
    final label = !full
        ? t('نزّل الطبعة كاملة')
        : size.isEmpty
            ? t('منزّلة على تليفونك')
            : tp('منزّلة على تليفونك · {s}', <String, String>{'s': size});
    final row = Row(
      children: [
        Icon(
          full ? Icons.offline_pin_rounded : Icons.download_rounded,
          size: 16,
          color: full ? p.accent : p.accent,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: p.accent,
            ),
          ),
        ),
      ],
    );
    if (full) return row;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _download(print),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: row,
      ),
    );
  }

  Future<void> _download(MushafPrint print) async {
    final f = MushafDownloader.one.start(print, widget.store);
    setState(() {});
    await f;
    final v = await widget.store.have(print);
    if (!mounted) return;
    setState(() => _have[print.key] = v);
  }

  Widget _row(MushafPrint print, Pal p) {
    final active = print.key == widget.active.key;
    final job = MushafDownloader.one.jobs.value[print.key];
    final have = _have[print.key];
    final full = (have?.pages ?? 0) >= kPageCount;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => Navigator.of(context).pop(print),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: Color.alphaBlend(
                p.accent.withValues(alpha: active ? .14 : .05),
                p.surface,
              ),
              border: Border.all(
                color: active
                    ? p.accent.withValues(alpha: .75)
                    : p.line(.08),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(print.name),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            t(print.note),
                            style: TextStyle(fontSize: 11.5, color: p.text2),
                          ),
                        ],
                      ),
                    ),
                    if (active)
                      Icon(Icons.check_circle_rounded, size: 20, color: p.accent),
                  ],
                ),
                const SizedBox(height: 6),
                _downloadLine(print, p, job, have, full),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
