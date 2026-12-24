import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'config.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Mode { signup, login, forgot }

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final name = TextEditingController(), email = TextEditingController(), password = TextEditingController();
  _Mode mode = _Mode.signup;
  bool busy = false, hide = true;
  String? error, note;

  void go(_Mode m) => setState(() { mode = m; error = null; note = null; });

  Future<void> submit() async {
    final mail = email.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) return setState(() => error = 'Sahi email likhein.');
    if (mode == _Mode.signup && name.text.trim().isEmpty) return setState(() => error = 'Apna naam likhein.');
    if (mode == _Mode.signup && password.text.length < 8) {
      return setState(() => error = 'Password kam az kam 8 harf ka hona chahiye.');
    }
    if (mode == _Mode.login && password.text.isEmpty) return setState(() => error = 'Password likhein.');
    setState(() { busy = true; error = null; note = null; });
    try {
      switch (mode) {
        case _Mode.signup:
          final res = await cloud.auth.signUp(
            email: mail, password: password.text, data: {'name': name.text.trim()},
            emailRedirectTo: siteUrl.isEmpty ? null : site('/'),
          );
          if (res.session == null) {
            mode = _Mode.login;
            note = 'Account ban gaya. $mail par tasdeeq ka link bheja hai. Link dabayein, phir yahan login karein.';
          }
        case _Mode.login:
          await cloud.auth.signInWithPassword(email: mail, password: password.text);
        case _Mode.forgot:
          await cloud.auth.resetPasswordForEmail(mail, redirectTo: siteUrl.isEmpty ? null : site('/reset'));
          mode = _Mode.login;
          note = 'Agar is email se account hai to naya password banane ka link bhej diya gaya hai. Email check karein.';
      }
    } catch (e) {
      error = explain(e);
    }
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (mode) {
      _Mode.signup => 'Account banayein',
      _Mode.login => 'Khush aamdeed',
      _Mode.forgot => 'Password bhool gaye?',
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AutofillGroup(child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: Logo(size: 68)),
                  const SizedBox(height: 18),
                  Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: navy)),
                  const SizedBox(height: 6),
                  Text(
                    mode == _Mode.forgot ? 'Apni email likhein, hum naya password banane ka link bhejenge.' : 'Safar mein aap ke apno ki nazar',
                    textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 15),
                  ),
                  const SizedBox(height: 28),
                  if (mode == _Mode.signup) ...[
                    Field(controller: name, label: 'Aap ka naam', maxLength: 60, autofill: AutofillHints.name),
                    const SizedBox(height: 12),
                  ],
                  Field(controller: email, label: 'Email', keyboard: TextInputType.emailAddress, autofill: AutofillHints.email),
                  if (mode != _Mode.forgot) ...[
                    const SizedBox(height: 12),
                    Field(
                      controller: password, label: 'Password', obscure: hide, onSubmit: (_) => submit(),
                      autofill: mode == _Mode.signup ? AutofillHints.newPassword : AutofillHints.password,
                      suffix: IconButton(
                        tooltip: hide ? 'Password dikhayein' : 'Password chhupayein',
                        icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: muted),
                        onPressed: () => setState(() => hide = !hide),
                      ),
                    ),
                  ],
                  if (mode == _Mode.login)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: () => go(_Mode.forgot), child: const Text('Password bhool gaye?')),
                    ),
                  if (error != null) ...[const SizedBox(height: 12), ErrorText(error!)],
                  if (note != null) ...[const SizedBox(height: 12), NoteText(note!)],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: busy ? const Spinner() : Text(switch (mode) {
                      _Mode.signup => 'Account banayein',
                      _Mode.login => 'Login',
                      _Mode.forgot => 'Link bhejein',
                    }),
                  ),
                  const SizedBox(height: 12),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(mode == _Mode.signup ? 'Pehle se account hai?' : 'Naye hain?', style: const TextStyle(color: muted)),
                    TextButton(
                      onPressed: () => go(mode == _Mode.signup ? _Mode.login : _Mode.signup),
                      child: Text(mode == _Mode.signup ? 'Login karein' : 'Account banayein'),
                    ),
                  ]),
                  if (mode == _Mode.signup && siteUrl.isNotEmpty)
                    TextButton(
                      onPressed: () => launchUrl(Uri.parse(site('/privacy')), mode: LaunchMode.externalApplication),
                      child: const Text('Account bana kar aap hamari Privacy Policy maan rahe hain',
                          textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 12)),
                    ),
                ],
              )),
            ),
          ),
        ),
      ),
    );
  }
}
