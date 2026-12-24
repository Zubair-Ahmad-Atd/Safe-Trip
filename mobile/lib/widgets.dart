import 'package:material_ui/material_ui.dart';
import 'theme.dart';

class Field extends StatelessWidget {
  const Field({super.key, required this.controller, required this.label, this.hint, this.keyboard, this.obscure = false, this.onSubmit, this.suffix, this.maxLength, this.autofill});
  final TextEditingController controller;
  final String label;
  final String? hint;
  final TextInputType? keyboard;
  final bool obscure;
  final void Function(String)? onSubmit;
  final Widget? suffix;
  final int? maxLength;
  final String? autofill;
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: keyboard,
        obscureText: obscure,
        autocorrect: false,
        enableSuggestions: false,
        maxLength: maxLength,
        onSubmitted: onSubmit,
        autofillHints: autofill == null ? null : [autofill!],
        decoration: InputDecoration(labelText: label, hintText: hint, suffixIcon: suffix, counterText: ''),
      );
}

class ErrorText extends StatelessWidget {
  const ErrorText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: danger.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          const Icon(Icons.error_outline, color: danger, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: danger))),
        ]),
      );
}

class NoteText extends StatelessWidget {
  const NoteText(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: ok.withValues(alpha: 0.09), borderRadius: BorderRadius.circular(10)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.check_circle_outline, color: ok, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: const TextStyle(color: ok))),
        ]),
      );
}

/// Khali list ke liye saaf sa paighaam.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.body});
  final IconData icon;
  final String title, body;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
        child: Column(children: [
          Container(
            height: 72, width: 72,
            decoration: BoxDecoration(color: navy.withValues(alpha: 0.06), shape: BoxShape.circle),
            child: Icon(icon, size: 34, color: navy),
          ),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(color: muted, height: 1.4)),
        ]),
      );
}

/// Haan/nahi wala sawal.
Future<bool> confirm(BuildContext context, {required String title, required String body, required String yes, bool dangerous = false}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Nahi')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: dangerous ? danger : navy, minimumSize: const Size(96, 44)),
          onPressed: () => Navigator.pop(d, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r == true;
}

class Spinner extends StatelessWidget {
  const Spinner({super.key, this.color = Colors.white});
  final Color color;
  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: color));
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
      );
}

/// 4 number ka PIN poochta hai. Jab 4 number poore hon, khud return karta hai.
Future<String?> askPin(BuildContext context, String title, {String? subtitle}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        if (subtitle != null) Padding(padding: const EdgeInsets.only(bottom: 12), child: Text(subtitle, style: const TextStyle(color: muted))),
        TextField(
          controller: controller,
          autofocus: true,
          obscureText: true,
          maxLength: 4,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 28, letterSpacing: 12),
          decoration: const InputDecoration(counterText: '', hintText: '••••'),
          onChanged: (v) {
            if (RegExp(r'^\d{4}$').hasMatch(v)) Navigator.pop(dialog, v);
          },
        ),
      ]),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Wapas'))],
    ),
  );
}

void toast(BuildContext context, String msg, {bool bad = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), backgroundColor: bad ? danger : ok));
}
