import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'notify.dart';
import 'theme.dart';
import 'widgets.dart';

/// Jin logon ka main khayal rakhta hoon, un ka live haal.
class PeopleView extends StatefulWidget {
  const PeopleView({super.key, required this.onChanged});
  final VoidCallback onChanged;
  @override
  State<PeopleView> createState() => _PeopleViewState();
}

class _PeopleViewState extends State<PeopleView> {
  List<Map<String, dynamic>>? people;
  List<String> invites = [];
  String? error;
  RealtimeChannel? channel;
  Timer? poll;
  final Map<String, String> known = {};

  @override
  void initState() {
    super.initState();
    load();
    channel = cloud
        .channel('watch')
        .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'trips', callback: (_) => load())
        .subscribe();
    poll = Timer.periodic(const Duration(seconds: 12), (_) => load());
  }

  @override
  void dispose() {
    poll?.cancel();
    if (channel != null) cloud.removeChannel(channel!);
    super.dispose();
  }

  Future<void> load() async {
    try {
      final rows = await cloud.rpc('my_people') as List;
      final inv = await cloud.rpc('waiting_invites') as List;
      if (!mounted) return;
      // Naya emergency: notification.
      for (final r in rows.cast<Map<String, dynamic>>()) {
        final id = r['trip_id'] as String?;
        if (id != null && r['status'] == 'emergency' && known[id] != 'emergency') {
          showAlert('EMERGENCY: ${r['name']}', '${reasonText[r['reason']] ?? 'Khatra'}. Nigehban kholein.', id.hashCode);
        }
        if (id != null) known[id] = r['status'] as String;
      }
      setState(() {
        people = List<Map<String, dynamic>>.from(rows);
        invites = inv.cast<String>();
        error = null;
      });
      widget.onChanged();
    } catch (e) {
      if (mounted) setState(() => error = explain(e));
    }
  }

  Future<void> enterCode([String? who]) async {
    final ctrl = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(who == null ? 'Code dalein' : '$who ka code dalein'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Jis ne aap ko add kiya, us ne jo 8 harf ka code bheja hai, wo yahan likhein.', style: TextStyle(color: muted)),
          const SizedBox(height: 12),
          TextField(controller: ctrl, autofocus: true, autocorrect: false, textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 22, letterSpacing: 3, fontWeight: FontWeight.w700), textAlign: TextAlign.center,
              decoration: const InputDecoration(hintText: 'ABCD2345')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Wapas')),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(80, 44)), onPressed: () => Navigator.pop(d, ctrl.text), child: const Text('Jorein')),
        ],
      ),
    );
    if (code == null || code.trim().isEmpty) return;
    try {
      final owner = await cloud.rpc('link_contact', params: {'invite': code}) as String;
      await load();
      if (mounted) toast(context, '$owner ke nigehban ban gaye');
    } catch (e) {
      if (mounted) toast(context, explain(e), bad: true);
    }
  }

  Future<void> stopWatching(Map<String, dynamic> p) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('${p['name']} ko hatayein?'),
        content: const Text('Aap ko un ke safar ki khabar aana band ho jayegi.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Nahi')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: danger, minimumSize: const Size(80, 44)), onPressed: () => Navigator.pop(d, true), child: const Text('Hatayein')),
        ],
      ),
    );
    if (yes != true) return;
    await cloud.rpc('stop_watching', params: {'person': p['id']});
    await load();
  }

  @override
  Widget build(BuildContext context) {
    final list = people;
    return RefreshIndicator(
      onRefresh: load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Kisi ne aap ko code bheja hai? Yahan dalein aur us ka safar live dekhein.', style: TextStyle(color: muted)),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: () => enterCode(), icon: const Icon(Icons.key_outlined, size: 20), label: const Text('Code dalein')),
          const SizedBox(height: 16),
          for (final who in invites)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              color: amber.withValues(alpha: 0.12),
              child: ListTile(
                leading: const Icon(Icons.mark_email_unread, color: amber),
                title: Text('$who ne aap ko add kiya hai'),
                subtitle: const Text('Email mein bheja code dal kar jurein'),
                trailing: TextButton(onPressed: () => enterCode(who), child: const Text('Code dalein')),
              ),
            ),
          if (error != null) ErrorText(error!),
          if (list == null && error == null) const Padding(padding: EdgeInsets.only(top: 40), child: Center(child: Spinner(color: navy))),
          if (list != null && list.isEmpty && invites.isEmpty)
            const Padding(padding: EdgeInsets.only(top: 48), child: Column(children: [
              Icon(Icons.favorite_border, size: 48, color: muted),
              SizedBox(height: 12),
              Text('Abhi aap kisi ke nigehban nahi', style: TextStyle(fontWeight: FontWeight.w600)),
              SizedBox(height: 4),
              Padding(padding: EdgeInsets.symmetric(horizontal: 24), child: Text(
                'Jab koi aap ko add kare ga, uska code yahan dal dein. Phir us ka safar yahan nazar aayega.',
                textAlign: TextAlign.center, style: TextStyle(color: muted))),
            ])),
          for (final p in list ?? const []) PersonCard(p: p, onRemove: () => stopWatching(p)),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class PersonCard extends StatelessWidget {
  const PersonCard({super.key, required this.p, required this.onRemove});
  final Map<String, dynamic> p;
  final VoidCallback onRemove;

  String clock(Object? iso) {
    if (iso == null) return '';
    final t = DateTime.parse(iso as String).toLocal();
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final status = p['status'] as String?;
    final emergency = status == 'emergency';
    final active = status == 'active';
    final lat = p['lat'] as num?, lng = p['lng'] as num?;
    final line = emergency
        ? (reasonText[p['reason']] ?? 'Khatra')
        : active
            ? 'Safar mein${(p['destination'] as String?)?.isNotEmpty == true ? ', ${p['destination']}' : ''}'
            : p['trip_id'] == null ? 'Abhi koi safar nahi' : 'Safar khatam, ${clock(p['ended_at'])}';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: emergency ? danger : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(p['name'] as String? ?? '', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: emergency ? Colors.white : ink))),
            if (emergency) const Pill('EMERGENCY', color: Colors.white)
            else if (active) const Pill('Safar jaari', color: ok),
            IconButton(onPressed: onRemove, icon: Icon(Icons.more_horiz, color: emergency ? Colors.white70 : muted), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
          ]),
          const SizedBox(height: 6),
          Text(line, style: TextStyle(color: emergency ? Colors.white : muted, fontWeight: emergency ? FontWeight.w600 : FontWeight.w400)),
          if (active || emergency) ...[
            const SizedBox(height: 10),
            Row(children: [
              Icon(Icons.schedule, size: 15, color: emergency ? Colors.white70 : muted),
              const SizedBox(width: 4),
              Text('Aakhri khabar ${clock(p['last_seen'])}', style: TextStyle(fontSize: 13, color: emergency ? Colors.white70 : muted)),
              if (p['battery'] != null) ...[
                const SizedBox(width: 12),
                Icon(Icons.battery_std, size: 15, color: emergency ? Colors.white70 : muted),
                const SizedBox(width: 2),
                Text('${p['battery']}%', style: TextStyle(fontSize: 13, color: emergency ? Colors.white70 : muted)),
              ],
            ]),
            if (lat != null && lng != null) ...[
              const SizedBox(height: 12),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: emergency ? Colors.white : navy,
                  side: BorderSide(color: emergency ? Colors.white : navy),
                  minimumSize: const Size.fromHeight(46),
                ),
                onPressed: () => launchUrl(Uri.parse('https://www.google.com/maps?q=$lat,$lng'), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.location_on, size: 18),
                label: const Text('Naqshe par dekhein'),
              )),
            ],
          ],
        ]),
      ),
    );
  }
}
