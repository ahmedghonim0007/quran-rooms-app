import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'account_auth.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop, TopBar;
import 'theme.dart';

/// الحساب بالإيميل: one screen with three faces — create an account, sign in,
/// and the code that turns a sign-up into a real account.
///
/// Nothing here sends mail by itself: the server decides whether a code can go
/// out at all, and when sending is off the screen says so plainly instead of
/// pretending it worked.
class AccountPage extends StatefulWidget {
  const AccountPage({super.key, this.startCreate = true});

  /// Which face the screen opens on: creating an account, or signing in to one
  /// that already exists. The toggle on the screen still switches between them.
  final bool startCreate;

  /// Tests open the code step directly, because reaching it needs a code to
  /// have been mailed. Nothing in the app ever sets this.
  @visibleForTesting
  static bool debugOpenCode = false;
  @override
  State<AccountPage> createState() => _AccountPageState();
}

enum _Step { start, code }

class _AccountPageState extends State<AccountPage> {
  _Step _step = _Step.start;
  bool _create = true; // create an account, or sign in to an existing one
  bool _busy = false;
  String? _err;
  String _email = '';

  final _mail = TextEditingController(text: accountEmail());
  final _pass = TextEditingController();
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _create = widget.startCreate;
    if (AccountPage.debugOpenCode) {
      _step = _Step.code;
      _email = 'name@example.com';
    }
  }

  @override
  void dispose() {
    _mail.dispose();
    _pass.dispose();
    _code.dispose();
    super.dispose();
  }

  bool get _mailOk => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_mail.text.trim());

  Future<void> _submit() async {
    final mail = _mail.text.trim().toLowerCase();
    final pass = _pass.text;
    if (!_mailOk) {
      setState(() => _err = 'الإيميل ده مش صحيح.');
      return;
    }
    if (pass.length < 8) {
      setState(() => _err = 'كلمة السر لازم تكون ٨ حروف على الأقل.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final e = _create ? await accountSignup(mail, pass) : await accountLogin(mail, pass);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (e == null) {
        _email = mail;
        if (_create) {
          _step = _Step.code;
        } else {
          _err = null;
        }
      } else {
        _err = accountErrorText(e);
      }
    });
    if (e == null && !_create) _done('تم الدخول');
  }

  Future<void> _confirm() async {
    final code = _code.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      setState(() => _err = 'اكتب الكود الستة أرقام اللي في الرسالة.');
      return;
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    final e = await accountVerify(_email, code);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = e == null ? null : accountErrorText(e);
    });
    if (e == null) _done('تم إنشاء الحساب');
  }

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    final e = await accountResend(_email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _err = e == null ? 'بعتنالك كود جديد.' : accountErrorText(e);
    });
  }

  void _done(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t(msg))));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(back: true, title: t('الحساب بالإيميل')),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
                  children: [
                    if (accountSignedIn) _signedIn(p) else _form(p),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _signedIn(Pal p) {
    return _card(p, [
      Row(children: [
        Icon(Icons.mark_email_read_outlined, color: p.icon, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('حسابك'), style: TextStyle(color: p.text, fontWeight: FontWeight.w800, fontSize: 13)),
            const SizedBox(height: 3),
            Text(accountEmail(), style: TextStyle(color: p.text2, fontSize: 12.5)),
          ]),
        ),
      ]),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () async {
          await accountSignOut();
          if (mounted) setState(() {});
        },
        icon: const Icon(Icons.logout_rounded, size: 18),
        label: Text(t('تسجيل الخروج')),
      ),
    ]);
  }

  Widget _form(Pal p) {
    if (_step == _Step.code) {
      return _card(p, [
        Text(
          tp('بعتنالك كود على {mail}', {'mail': _email}),
          style: TextStyle(color: p.text2, fontSize: 12.5, height: 1.7),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _code,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          textAlign: TextAlign.center,
          style: TextStyle(color: p.text, fontSize: 20, letterSpacing: 8, fontWeight: FontWeight.w800),
          decoration: InputDecoration(hintText: t('الكود اللي في الرسالة'), hintStyle: TextStyle(color: p.dim, fontSize: 13, letterSpacing: 0)),
          onSubmitted: (_) => _confirm(),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _busy ? null : _confirm,
          child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(t('تأكيد')),
        ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: _busy ? null : _resend,
          child: Text(t('إعادة إرسال الكود')),
        ),
      ]);
    }
    return _card(p, [
      Row(children: [
        Expanded(
          child: _tab(p, t('إنشاء حساب'), _create, () => setState(() => _create = true)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _tab(p, t('تسجيل الدخول'), !_create, () => setState(() => _create = false)),
        ),
      ]),
      const SizedBox(height: 18),
      Text(t('الإيميل'), style: TextStyle(color: p.text2, fontSize: 12, fontWeight: FontWeight.w700)),
      const SizedBox(height: 7),
      TextField(
        controller: _mail,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        style: TextStyle(color: p.text, fontSize: 14),
        decoration: InputDecoration(hintText: 'name@example.com', hintStyle: TextStyle(color: p.dim, fontSize: 13)),
      ),
      const SizedBox(height: 14),
      Text(t('كلمة السر'), style: TextStyle(color: p.text2, fontSize: 12, fontWeight: FontWeight.w700)),
      const SizedBox(height: 7),
      TextField(
        controller: _pass,
        obscureText: true,
        style: TextStyle(color: p.text, fontSize: 14),
        decoration: InputDecoration(hintText: t('٨ حروف على الأقل'), hintStyle: TextStyle(color: p.dim, fontSize: 13)),
        onSubmitted: (_) => _submit(),
      ),
      const SizedBox(height: 18),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: _busy
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : Text(t(_create ? 'إنشاء حساب' : 'تسجيل الدخول')),
      ),
    ]);
  }

  Widget _tab(Pal p, String label, bool on, VoidCallback tap) {
    return GestureDetector(
      onTap: tap,
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? p.accent.withValues(alpha: .16) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: on ? p.accent.withValues(alpha: .55) : p.line(.12)),
        ),
        child: Text(
          label,
          style: TextStyle(color: on ? p.text : p.text2, fontWeight: on ? FontWeight.w800 : FontWeight.w600, fontSize: 12.5),
        ),
      ),
    );
  }

  Widget _card(Pal p, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line(.10)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
        if (_err != null) ...[
          const SizedBox(height: 12),
          Row(children: [
            Icon(Icons.error_outline_rounded, color: p.text2, size: 17),
            const SizedBox(width: 8),
            Expanded(
              child: Text(t(_err!), style: TextStyle(color: p.text2, fontSize: 12, height: 1.6)),
            ),
          ]),
        ],
      ],
    );
  }
}
