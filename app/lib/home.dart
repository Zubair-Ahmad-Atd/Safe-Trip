import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'config.dart';
import 'contacts.dart';
import 'people.dart';
import 'recorder.dart';
import 'theme.dart';
import 'trip.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int tab = 0;
  String name = '';
  bool hasPin = false, hasDuress = false, loading = true;
  String? error;
  int waiting = 0;
  List<Map<String, dynamic>> contacts = [];

  Map<String, dynamic>? openTripRow;
  bool tripScreenOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
    resumeOpenTrip();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !tripScreenOpen) resumeOpenTrip();
  }

  Future<void> load() async {
    try {
      final profile = await cloud.from('profiles').select('name').eq('id', myId!).maybeSingle();
      final pin = await cloud.rpc('has_pin') as bool;
      final duress = await cloud.rpc('has_duress_pin') as bool;
      final invites = await cloud.rpc('waiting_invites') as List;
      final mine = await cloud.from('contacts').select().order('id');
      if (!mounted) return;
      setState(() {
        contacts = List<Map<String, dynamic>>.from(mine);
        name = (profile?['name'] as String?) ?? '';
        hasPin = pin;
        hasDuress = duress;
        waiting = invites.length;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted) setState(() { loading = false; error = explain(e); });
    }
  }

  Future<void> resumeOpenTrip() async {
    try {
      final open = await cloud.from('trips').select().eq('user_id', myId!).neq('status', 'ended').maybeSingle();
      if (!mounted) return;
      setState(() => openTripRow = open);
      if (open != null && !tripScreenOpen) openTrip(open);
    } catch (_) {}
  }

  Future<void> openTrip(Map<String, dynamic> trip) async {
    if (tripScreenOpen) return;
    tripScreenOpen = true;
    try {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TripPage(trip: trip)));
    } finally {
      tripScreenOpen = false;
    }
    if (mounted) await resumeOpenTrip();
  }

  Future<bool> ensurePin() async {
    if (hasPin) return true;
    final pin = await askPin(context, 'Naya 4 number ka PIN', subtitle: 'Safar khatam karne ke liye yehi PIN chahiye hoga. Ise yaad rakhein.');
    if (pin == null) return false;
    try {
      await cloud.rpc('set_pin', params: {'new_pin': pin});
      setState(() => hasPin = true);
      return true;
    } catch (e) {
      if (mounted) toast(context, explain(e), bad: true);
      return false;
    }
  }

  Future<void> openContacts() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ContactsPage()));
    await load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: Spinner(color: navy)));
    final tabs = [
      SafarTab(home: this),
      AfradTab(onChanged: load),
      SettingsTab(home: this),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(children: [const Logo(size: 28, onDark: true), const SizedBox(width: 10), const Text('Nigehban')]),
      ),
      body: error != null && name.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const EmptyState(icon: Icons.wifi_off, title: 'Raabta nahi hua', body: 'Internet check karein aur dobara koshish karein.'),
              FilledButton(onPressed: load, child: const Text('Dobara koshish karein')),
            ])))
          : IndexedStack(index: tab, children: tabs),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Mera Safar'),
          NavigationDestination(
            icon: Badge(isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.favorite_outline)),
            selectedIcon: const Icon(Icons.favorite),
            label: 'Mere Afrad',
          ),
          const NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

// ---------------- MERA SAFAR ----------------

class SafarTab extends StatefulWidget {
  const SafarTab({super.key, required this.home});
  final HomePageState home;
  @override
  State<SafarTab> createState() => _SafarTabState();
}

class _SafarTabState extends State<SafarTab> {
  final destination = TextEditingController();
  double minutes = 20;
  bool preRecord = false, busy = false;
  String? error;

  HomePageState get home => widget.home;

  Future<void> guard(Future<void> Function() work) async {
    setState(() { busy = true; error = null; });
    try {
      await work();
    } catch (e) {
      error = explain(e);
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> start() async {
    if (home.contacts.isEmpty) {
      final add = await confirm(context,
          title: 'Abhi koi nigehban nahi',
          body: 'Alert hone par kisi ko khabar nahi jayegi. Pehle ghar wale ko add karein.',
          yes: 'Add karein');
      if (add) await home.openContacts();
      return;
    }
    if (!await home.ensurePin()) return;
    Map<String, dynamic>? trip;
    await guard(() async {
      final problem = await askPermissions();
      if (problem != null) { error = problem; return; }
      trip = await cloud.rpc('start_trip', params: {
        'minutes': minutes.round(), 'destination': destination.text.trim(), 'record_first': preRecord,
      }) as Map<String, dynamic>;
    });
    if (trip != null && mounted) {
      destination.clear();
      home.openTrip(trip!);
    } else if (error != null && error!.contains('pehle se')) {
      home.resumeOpenTrip();
    }
  }

  Future<void> sos() async {
    final yes = await confirm(context,
        title: 'SOS bhejein?',
        body: 'Aap ke sab nigehbanon ko foran alert, live location aur saboot jana shuru ho jayega.',
        yes: 'Haan, SOS', dangerous: true);
    if (!yes || !mounted) return;
    if (!await home.ensurePin()) return;
    Map<String, dynamic>? trip;
    await guard(() async {
      await askPermissions();
      trip = await cloud.rpc('start_sos', params: {'why': 'sos'}) as Map<String, dynamic>;
    });
    if (trip != null && mounted) home.openTrip(trip!);
  }

  String get arrival {
    final t = DateTime.now().add(Duration(minutes: minutes.round()));
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  @override
  Widget build(BuildContext context) {
    final open = home.openTripRow;
    final linked = home.contacts.where((c) => c['contact_id'] != null).length;
    final total = home.contacts.length;
    return RefreshIndicator(
      onRefresh: home.load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Assalam o alaikum${home.name.isEmpty ? '' : ', ${home.name.split(' ').first}'}',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: navy)),
          const SizedBox(height: 4),
          const Text('Aaj kahan ja rahe hain?', style: TextStyle(color: muted)),
          const SizedBox(height: 16),
          if (open != null) ...[
            Card(
              color: open['status'] == 'emergency' ? danger : navy,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: const Icon(Icons.shield, color: Colors.white),
                title: Text(open['status'] == 'emergency' ? 'Alert jaari hai' : 'Safar jaari hai',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                subtitle: const Text('Kholein aur PIN se khatam karein', style: TextStyle(color: Colors.white70)),
                trailing: const Icon(Icons.chevron_right, color: Colors.white),
                onTap: () => home.openTrip(open),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Card(child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Field(controller: destination, label: 'Manzil (jaise: Daftar, Ammi ka ghar)', maxLength: 80),
              const SizedBox(height: 18),
              Row(children: [
                const Icon(Icons.schedule, size: 18, color: navy),
                const SizedBox(width: 6),
                Text('${minutes.round()} minute', style: const TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('Pohanch: $arrival tak', style: const TextStyle(color: muted, fontSize: 13)),
              ]),
              Slider(value: minutes, min: 5, max: 120, divisions: 23, label: '${minutes.round()} min', activeColor: navy, onChanged: (v) => setState(() => minutes = v)),
              Wrap(spacing: 8, children: [
                for (final m in const [10, 20, 30, 45, 60])
                  ChoiceChip(label: Text('$m min'), selected: minutes.round() == m, onSelected: (_) => setState(() => minutes = m.toDouble())),
              ]),
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: preRecord,
                activeThumbColor: navy,
                onChanged: (v) => setState(() => preRecord = v),
                title: const Text('Shuru se recording', style: TextStyle(fontWeight: FontWeight.w600)),
                subtitle: const Text('Photo aur awaaz pehle se mehfooz. Nigehbanon ko sirf alert par dikhengi, warna khud mit jayengi.', style: TextStyle(color: muted, fontSize: 13)),
              ),
              if (error != null) ...[const SizedBox(height: 8), ErrorText(error!)],
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: busy || open != null ? null : start,
                icon: busy ? const SizedBox.shrink() : const Icon(Icons.play_arrow_rounded),
                label: busy ? const Spinner() : const Text('Safar shuru karein'),
              ),
            ]),
          )),
          const SizedBox(height: 14),
          Card(child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: CircleAvatar(backgroundColor: total == 0 ? amber.withValues(alpha: 0.18) : ok.withValues(alpha: 0.12),
                child: Icon(Icons.group, color: total == 0 ? amber : ok)),
            title: const Text('Mere nigehban', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(total == 0
                ? 'Abhi koi nahi. Ghar wale ko add karein.'
                : '$total mein se $linked jur chuke${linked < total ? ', baqi ko code bhejein' : ''}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: home.openContacts,
          )),
          const SizedBox(height: 14),
          Card(child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: busy ? null : sos,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Container(
                  height: 60, width: 60,
                  decoration: const BoxDecoration(color: danger, shape: BoxShape.circle),
                  child: const Icon(Icons.sos, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 16),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('SOS', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18)),
                  SizedBox(height: 2),
                  Text('Safar ke baghair bhi foran alert', style: TextStyle(color: muted, fontSize: 13)),
                ])),
                const Icon(Icons.chevron_right, color: muted),
              ]),
            ),
          )),
          const SizedBox(height: 18),
          const _Tips(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Tips extends StatelessWidget {
  const _Tips();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: navy.withValues(alpha: 0.05), borderRadius: BorderRadius.circular(16)),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Safar ke dauran', style: TextStyle(fontWeight: FontWeight.w700)),
          SizedBox(height: 10),
          _Tip(Icons.touch_app, 'Kaali screen par 3 tez tap: khamosh alert'),
          _Tip(Icons.pan_tool_alt, 'Screen daba kar rakhein: PIN se safar khatam'),
          _Tip(Icons.lock_person, 'Dabao wala PIN: safar khatam dikhega, alert chala jayega'),
          _Tip(Icons.power_settings_new, 'Koi phone band kare to bhi alert'),
        ]),
      );
}

class _Tip extends StatelessWidget {
  const _Tip(this.icon, this.text);
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Icon(icon, size: 18, color: navy),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13.5))),
        ]),
      );
}

// ---------------- SETTINGS ----------------

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key, required this.home});
  final HomePageState home;

  Future<void> editName(BuildContext context) async {
    final ctrl = TextEditingController(text: home.name);
    final v = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Naam badlein'),
        content: TextField(controller: ctrl, autofocus: true, maxLength: 60, decoration: const InputDecoration(counterText: '')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Wapas')),
          FilledButton(style: FilledButton.styleFrom(minimumSize: const Size(80, 44)), onPressed: () => Navigator.pop(d, ctrl.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (v != null && v.isNotEmpty) {
      await cloud.rpc('set_name', params: {'new_name': v});
      await home.load();
    }
  }

  Future<void> changePin(BuildContext context) async {
    if (home.hasPin) {
      final old = await askPin(context, 'Purana PIN');
      if (old == null || !context.mounted) return;
      final neu = await askPin(context, 'Naya PIN');
      if (neu == null) return;
      try {
        await cloud.rpc('set_pin', params: {'new_pin': neu, 'old_pin': old});
        if (context.mounted) toast(context, 'PIN badal gaya');
      } catch (e) {
        if (context.mounted) toast(context, explain(e), bad: true);
      }
    } else {
      await home.ensurePin();
    }
  }

  Future<void> setDuress(BuildContext context) async {
    final pin = await askPin(context, 'Apna asli PIN', subtitle: 'Tasdeeq ke liye');
    if (pin == null || !context.mounted) return;
    final duress = await askPin(context, 'Dabao wala PIN', subtitle: 'Koi zabardasti PIN mangwaye to ye dalein. Safar "khatam" dikhega, lekin ghar walon ko khamoshi se alert chala jayega.');
    if (duress == null) return;
    try {
      await cloud.rpc('set_duress_pin', params: {'pin': pin, 'duress': duress});
      await home.load();
      if (context.mounted) toast(context, 'Dabao wala PIN set ho gaya');
    } catch (e) {
      if (context.mounted) toast(context, explain(e), bad: true);
    }
  }

  Future<void> logout(BuildContext context) async {
    final yes = await confirm(context, title: 'Logout karein?', body: 'Dobara istemal ke liye email aur password chahiye hoga.', yes: 'Logout');
    if (yes) await cloud.auth.signOut();
  }

  Future<void> deleteAccount(BuildContext context) async {
    final yes = await confirm(context,
        title: 'Account hamesha ke liye delete karein?',
        body: 'Aap ka account, sab safar, location, photo aur awaaz, aur nigehbanon ki list mita di jayegi. Ye wapas nahi ho sakta.',
        yes: 'Delete karein', dangerous: true);
    if (!yes || !context.mounted) return;
    showDialog<void>(context: context, barrierDismissible: false,
        builder: (_) => const AlertDialog(content: Row(children: [Spinner(color: navy), SizedBox(width: 16), Text('Delete ho raha hai...')])));
    try {
      final files = List<String>.from(await cloud.rpc('begin_delete_account') as List);
      for (var i = 0; i < files.length; i += 100) {
        await cloud.storage.from('evidence').remove(files.sublist(i, (i + 100).clamp(0, files.length)));
      }
      await cloud.rpc('delete_my_account');
      await cloud.auth.signOut();
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        toast(context, explain(e), bad: true);
      }
    }
  }

  Future<void> openSite(String path) => launchUrl(Uri.parse(site(path)), mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: CircleAvatar(backgroundColor: navy,
                child: Text(home.name.isEmpty ? '?' : home.name.characters.first.toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
            title: Text(home.name.isEmpty ? 'Apna naam likhein' : home.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(cloud.auth.currentUser?.email ?? ''),
            trailing: IconButton(tooltip: 'Naam badlein', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => editName(context)),
          )),
          const SizedBox(height: 20),
          const _Section('Mehfoozi'),
          Card(child: Column(children: [
            ListTile(
              leading: const Icon(Icons.pin_outlined, color: navy),
              title: Text(home.hasPin ? 'PIN badlein' : 'PIN banayein'),
              subtitle: const Text('Safar khatam karne ke liye'),
              trailing: home.hasPin ? const Pill('Set', color: ok) : const Pill('Zaroori', color: Color(0xFFB7791F)),
              onTap: () => changePin(context),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.lock_person_outlined, color: navy),
              title: Text(home.hasDuress ? 'Dabao wala PIN badlein' : 'Dabao wala PIN banayein'),
              subtitle: Text(home.hasPin ? 'Zabardasti par: safar khatam dikhe, alert chala jaye' : 'Pehle asal PIN banayein'),
              trailing: home.hasDuress ? const Pill('Set', color: ok) : null,
              enabled: home.hasPin,
              onTap: home.hasPin ? () => setDuress(context) : null,
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.group_outlined, color: navy),
              title: const Text('Mere nigehban'),
              subtitle: Text('${home.contacts.length} log'),
              trailing: const Icon(Icons.chevron_right),
              onTap: home.openContacts,
            ),
          ])),
          const SizedBox(height: 20),
          const _Section('Madad'),
          Card(child: Column(children: [
            if (siteUrl.isNotEmpty) ...[
              ListTile(leading: const Icon(Icons.help_outline, color: navy), title: const Text('Nigehban kaise kaam karta hai'),
                  trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => openSite('/#kaise')),
              const Divider(height: 1),
              ListTile(leading: const Icon(Icons.privacy_tip_outlined, color: navy), title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.open_in_new, size: 18), onTap: () => openSite('/privacy')),
              const Divider(height: 1),
            ],
            const ListTile(leading: Icon(Icons.local_police_outlined, color: danger), title: Text('Foran khatre mein 15 par call karein'),
                subtitle: Text('Nigehban police ki jagah nahi leta')),
          ])),
          const SizedBox(height: 20),
          const _Section('Account'),
          Card(child: Column(children: [
            ListTile(leading: const Icon(Icons.logout, color: navy), title: const Text('Logout'), onTap: () => logout(context)),
            const Divider(height: 1),
            ListTile(leading: const Icon(Icons.delete_forever_outlined, color: danger),
                title: const Text('Account delete karein', style: TextStyle(color: danger)), onTap: () => deleteAccount(context)),
          ])),
          const SizedBox(height: 20),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (_, snap) => Center(child: Text(
              snap.hasData ? 'Nigehban ${snap.data!.version}' : 'Nigehban',
              style: const TextStyle(color: muted, fontSize: 12),
            )),
          ),
          const SizedBox(height: 12),
        ],
      );
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(text.toUpperCase(), style: const TextStyle(color: muted, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 1)),
      );
}
