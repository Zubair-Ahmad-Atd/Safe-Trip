import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import 'cloud.dart';
import 'config.dart';
import 'theme.dart';
import 'widgets.dart';

/// Mere nigehban: jinhein mere khatre ki khabar jati hai.
class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});
  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> {
  List<Map<String, dynamic>>? contacts;
  String? error;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final rows = await cloud.from('contacts').select().order('id');
      if (mounted) setState(() { contacts = List<Map<String, dynamic>>.from(rows); error = null; });
    } catch (e) {
      if (mounted) setState(() => error = explain(e));
    }
  }

  Future<void> add() async {
    final added = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _AddSheet(),
    );
    if (added == null) return;
    await load();
    if (mounted) share(added);
  }

  Future<void> remove(Map<String, dynamic> c) async {
    final yes = await confirm(context,
        title: '${c['name']} ko hatayein?', body: 'In ko aap ke safar aur alert ki khabar nahi milegi.', yes: 'Hatayein', dangerous: true);
    if (!yes) return;
    try {
      await cloud.from('contacts').delete().eq('id', c['id'] as int);
      await load();
    } catch (e) {
      if (mounted) toast(context, explain(e), bad: true);
    }
  }

  void share(Map<String, dynamic> c) {
    final code = c['code'] as String;
    final link = siteUrl.isEmpty ? '' : '\n\nYa is link se jurein: ${site('/?code=$code')}';
    SharePlus.instance.share(ShareParams(
      subject: 'Nigehban par mera nigehban banein',
      text: 'Assalam o alaikum! Main ne aap ko Nigehban par apna nigehban banaya hai. '
          'Khatre mein aap ko meri live location aur alert milega.\n\n'
          'Nigehban app ya website mein ye code dalein: $code$link',
    ));
  }

  @override
  Widget build(BuildContext context) {
    final list = contacts;
    return Scaffold(
      appBar: AppBar(title: const Text('Mere nigehban')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: navy, foregroundColor: Colors.white,
        onPressed: add, icon: const Icon(Icons.person_add_alt_1), label: const Text('Nigehban add karein'),
      ),
      body: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            const Text('Khatre mein in sab ko foran khabar jati hai. Har ek ko us ka code bhejein; code dalte hi wo jur jate hain.',
                style: TextStyle(color: muted)),
            const SizedBox(height: 16),
            if (error != null) ErrorText(error!),
            if (list == null && error == null) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: Spinner(color: navy))),
            if (list != null && list.isEmpty)
              const EmptyState(icon: Icons.group_add, title: 'Abhi koi nigehban nahi',
                  body: 'Ammi, Abbu, bhai ya dost: jis par bharosa ho, use add karein. Aap 10 log tak add kar sakte hain.'),
            for (final c in list ?? const <Map<String, dynamic>>[]) _ContactTile(c: c, onShare: () => share(c), onRemove: () => remove(c)),
          ],
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.c, required this.onShare, required this.onRemove});
  final Map<String, dynamic> c;
  final VoidCallback onShare, onRemove;
  @override
  Widget build(BuildContext context) {
    final linked = c['contact_id'] != null;
    final code = c['code'] as String;
    final name = c['name'] as String? ?? '';
    final email = c['email'] as String?;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        child: Row(children: [
          CircleAvatar(
            backgroundColor: linked ? ok.withValues(alpha: 0.12) : amber.withValues(alpha: 0.16),
            child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: TextStyle(color: linked ? ok : const Color(0xFFB7791F), fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
            if (email != null && email.isNotEmpty) Text(email, style: const TextStyle(color: muted, fontSize: 12.5)),
            const SizedBox(height: 6),
            if (linked)
              const Pill('Jur gaye', color: ok)
            else
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: code));
                  toast(context, 'Code copy ho gaya');
                },
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Pill('Code ka intezar', color: Color(0xFFB7791F)),
                  const SizedBox(width: 8),
                  Text(code, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, letterSpacing: 1.5)),
                  const SizedBox(width: 4),
                  const Icon(Icons.copy, size: 14, color: muted),
                ]),
              ),
          ])),
          if (!linked) IconButton(tooltip: 'Code bhejein', onPressed: onShare, icon: const Icon(Icons.share, size: 20, color: navy)),
          IconButton(tooltip: 'Hatayein', onPressed: onRemove, icon: const Icon(Icons.delete_outline, size: 20, color: muted)),
        ]),
      ),
    );
  }
}

class _AddSheet extends StatefulWidget {
  const _AddSheet();
  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final name = TextEditingController(), email = TextEditingController();
  bool busy = false;
  String? error;

  Future<void> save() async {
    final nm = name.text.trim(), mail = email.text.trim().toLowerCase();
    if (nm.isEmpty) return setState(() => error = 'Naam likhein');
    if (mail.isNotEmpty && !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) {
      return setState(() => error = 'Sahi email likhein, ya khali chhor dein');
    }
    setState(() { busy = true; error = null; });
    try {
      final row = await cloud.from('contacts').insert({'name': nm, if (mail.isNotEmpty) 'email': mail}).select().single();
      if (mounted) Navigator.pop(context, row);
    } catch (e) {
      if (mounted) setState(() { busy = false; error = explain(e); });
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Naya nigehban', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text('Email dein to khatre mein email bhi jayegi, aur code bhi email par chala jayega.', style: TextStyle(color: muted)),
          const SizedBox(height: 16),
          Field(controller: name, label: 'Naam (jaise: Ammi)', maxLength: 60),
          const SizedBox(height: 12),
          Field(controller: email, label: 'Email (marzi)', keyboard: TextInputType.emailAddress, onSubmit: (_) => save()),
          if (error != null) ...[const SizedBox(height: 12), ErrorText(error!)],
          const SizedBox(height: 16),
          FilledButton(onPressed: busy ? null : save, child: busy ? const Spinner() : const Text('Add kar ke code bhejein')),
        ]),
      );
}
