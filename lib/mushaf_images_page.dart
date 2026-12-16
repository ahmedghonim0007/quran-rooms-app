/// المصحف بالصور: the printed Madinah page itself, the way the paper looks.
///
/// The pages are the King Fahd Complex's own Madinah mushaf, which the Complex
/// publishes as a free digital copy for use in software and on websites. We
/// never touch the text: the page is a picture of the print, downloaded once
/// and kept on the phone, so it reads the same with no internet after that.
///
/// Nothing here is bundled in the app: a page is fetched the first time it is
/// opened (about 200 KB) and kept, which costs his download quota only for the
/// pages he actually reads.
library;

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'i18n.dart';
import 'mushaf_pages.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// Where a page comes from. The mirror carries the Complex's own pages as PNG,
/// light and dark, one file per page, served over a CDN so a page arrives fast.
const String kMushafPagesBase =
    'https://cdn.jsdelivr.net/gh/SakinaDevGroup/mushaf-madani-cdn@main';

String mushafPageUrl(int page, {bool night = false}) =>
    '$kMushafPagesBase/${night ? 'dark' : 'light'}/p$page.png';

/// A page as bytes, or null when it could not be had.
typedef MushafPageFetcher = Future<Uint8List?> Function(int page, bool night);

class MushafPagesPage extends StatefulWidget {
  const MushafPagesPage({super.key, this.fetchPage, this.startPage});

  /// Left out in the app; a test hands its own so a render needs no network.
  final MushafPageFetcher? fetchPage;
  final int? startPage;

  @override
  State<MushafPagesPage> createState() => _MushafPagesPageState();
}

class _MushafPagesPageState extends State<MushafPagesPage> {
  int page = 1;
  bool night = false;
  bool loading = true;
  String why = '';

  final Map<String, Uint8List?> _memory = <String, Uint8List?>{};
  final TransformationController _zoom = TransformationController();

  @override
  void initState() {
    super.initState();
    page = (widget.startPage ?? 1).clamp(1, kPageCount);
    _open();
  }

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  String _key(int p) => '${night ? 'd' : 'l'}$p';

  Future<void> _open() async {
    setState(() {
      loading = true;
      why = '';
    });
    final bytes = await _bytesFor(page);
    if (!mounted) return;
    setState(() {
      loading = false;
      why = bytes == null ? t('الصفحة ماجتش، جرب تاني') : '';
    });
    // The next pages, so a turn is instant instead of a wait.
    unawaited(_bytesFor(page + 1));
    unawaited(_bytesFor(page - 1));
  }

  Future<Uint8List?> _bytesFor(int p) async {
    if (p < 1 || p > kPageCount) return null;
    final key = _key(p);
    if (_memory.containsKey(key)) return _memory[key];
    final fetch = widget.fetchPage;
    Uint8List? bytes;
    if (fetch != null) {
      bytes = await fetch(p, night);
    } else {
      bytes = await _cached(p);
    }
    _memory[key] = bytes;
    return bytes;
  }

  /// The page on the phone if it is already there, otherwise one download.
  Future<Uint8List?> _cached(int p) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final folder = Directory('${dir.path}/mushaf_pages');
      if (!await folder.exists()) await folder.create(recursive: true);
      final file = File('${folder.path}/${night ? 'd' : 'l'}$p.png');
      if (await file.exists() && await file.length() > 1000) {
        return await file.readAsBytes();
      }
      final r = await http
          .get(Uri.parse(mushafPageUrl(p, night: night)))
          .timeout(const Duration(seconds: 25));
      if (r.statusCode != 200 || r.bodyBytes.length < 1000) return null;
      await file.writeAsBytes(r.bodyBytes, flush: true);
      return r.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  void _turn(int by) {
    final next = (page + by).clamp(1, kPageCount);
    if (next == page) return;
    setState(() {
      page = next;
      _zoom.value = Matrix4.identity();
    });
    _open();
  }

  void _flipNight() {
    setState(() => night = !night);
    _open();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final bytes = _memory[_key(page)];
    return Scaffold(
      backgroundColor: night ? const Color(0xFF0B0B0D) : p.bg,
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
                      t('المصحف'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _flipNight,
                    icon: Icon(
                      night ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                      color: p.icon,
                    ),
                    tooltip: t('المظهر'),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: () => _turn(-1),
                    icon: Icon(Icons.chevron_right_rounded, color: p.icon),
                    tooltip: t('الصفحة السابقة'),
                    visualDensity: VisualDensity.compact,
                  ),
                  Text(
                    arDigits(page),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.icon,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _turn(1),
                    icon: Icon(Icons.chevron_left_rounded, color: p.icon),
                    tooltip: t('الصفحة التالية'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                // A drag across the page turns it, the way a paper mushaf is
                // turned: from the right in a right-to-left book.
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() < 250) return;
                  _turn(v > 0 ? -1 : 1);
                },
                child: bytes == null
                    ? Center(
                        child: loading
                            ? CircularProgressIndicator(color: p.accent)
                            : Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  why.isEmpty ? t('الصفحة ماجتش، جرب تاني') : why,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: p.text2,
                                  ),
                                ),
                              ),
                      )
                    : InteractiveViewer(
                        transformationController: _zoom,
                        minScale: 1,
                        maxScale: 4,
                        child: Image.memory(
                          bytes,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.medium,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
