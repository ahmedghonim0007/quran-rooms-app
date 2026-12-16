/// إعدادات المصحف: everything that changes how the mushaf looks and behaves
/// lives here, inside the mushaf itself, and nowhere in the app's own settings.
///
/// Three things for now: the print, the colour of the paper, and the tajweed
/// page. The ayah tools are on the page itself, under a long press.
library;

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'mushaf_images_page.dart';
import 'mushaf_look.dart';
import 'mushaf_print.dart';
import 'mushaf_print_page.dart';
import 'theme.dart';

class MushafSettingsPage extends StatefulWidget {
  const MushafSettingsPage({
    super.key,
    required this.print,
    required this.look,
    required this.store,
    this.onTajweed,
  });

  final MushafPrint print;
  final MushafLook look;
  final MushafPageStore store;

  /// Opens the tajweed page. Left out where it is not offered.
  final VoidCallback? onTajweed;

  @override
  State<MushafSettingsPage> createState() => _MushafSettingsPageState();
}

class _MushafSettingsPageState extends State<MushafSettingsPage> {
  late MushafPrint _print = widget.print;
  late MushafLook _look = widget.look;

  Future<void> _pickPrint() async {
    final picked = await Navigator.of(context).push<MushafPrint>(
      MaterialPageRoute<MushafPrint>(
        builder: (_) => MushafPrintPage(active: _print, store: widget.store),
      ),
    );
    if (picked == null || picked.key == _print.key) return;
    await saveMushafPrint(picked);
    if (!mounted) return;
    setState(() => _print = picked);
  }

  Future<void> _pickLook(MushafLook look) async {
    await saveMushafLook(look);
    if (!mounted) return;
    setState(() => _look = look);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        Navigator.of(context).pop(<String, Object>{
          'print': _print,
          'look': _look,
        });
      },
      child: Scaffold(
        backgroundColor: p.bg,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 8, 2),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(<String, Object>{
                        'print': _print,
                        'look': _look,
                      }),
                      icon: Icon(Icons.arrow_back_rounded, color: p.icon),
                      tooltip: t('رجوع'),
                      visualDensity: VisualDensity.compact,
                    ),
                    Expanded(
                      child: Text(
                        t('إعدادات المصحف'),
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
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  children: [
                    _heading(p, t('الطبعة')),
                    _card(
                      p,
                      child: _link(p, t(_print.name), t(_print.note), _pickPrint),
                    ),
                    const SizedBox(height: 14),
                    _heading(p, t('لون الصفحة')),
                    _card(
                      p,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t('الحروف ما بتتغيرش. الورق اللي وراها هو اللي بياخد اللون، ويفضل فيه أبيض.'),
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.5,
                              color: p.text2,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: 6,
                            runSpacing: 10,
                            children: [
                              for (final look in kMushafLooks)
                                _swatch(look, p),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (widget.onTajweed != null) ...[
                      const SizedBox(height: 14),
                      _heading(p, t('التجويد')),
                      _card(
                        p,
                        child: _link(
                          p,
                          t('المصحف المجوّد'),
                          t('الحروف بلون كل حكم، وتحتها مفتاح الألوان'),
                          widget.onTajweed!,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// A row that opens something: the title, the line under it, and the chevron.
  Widget _link(Pal p, String title, String sub, VoidCallback onTap) => InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sub,
                      style: TextStyle(fontSize: 11.5, color: p.text2),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.icon),
            ],
          ),
        ),
      );

  Widget _heading(Pal p, String text) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(4, 4, 4, 8),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: p.dim,
          ),
        ),
      );

  Widget _card(Pal p, {required Widget child}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.line(.1)),
        ),
        child: child,
      );

  Widget _swatch(MushafLook look, Pal p) {
    final on = look.key == _look.key;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _pickLook(look),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 42,
            height: 46,
            decoration: BoxDecoration(
              color: paperFor(look),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: on ? p.accent : p.line(.14),
                width: on ? 2 : 1,
              ),
            ),
            child: on
                ? Icon(Icons.check_rounded, size: 20, color: p.accent)
                : null,
          ),
          const SizedBox(height: 5),
          Text(
            t(look.name),
            style: TextStyle(
              fontSize: 10,
              fontWeight: on ? FontWeight.w800 : FontWeight.w600,
              color: on ? p.accent : p.text2,
            ),
          ),
        ],
      ),
    );
  }
}
