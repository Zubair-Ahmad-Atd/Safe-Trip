import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'cloud.dart';
import 'config.dart';
import 'contacts.dart';
import 'people.dart';
import 'practice.dart';
import 'recorder.dart';
import 'theme.dart';
import 'tour.dart';
import 'trip.dart';
import 'widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => HomePageState();
}

class HomePageState extends State<HomePage> with WidgetsBindingObserver {
  int tab = 0, side = 0;
  final formKey = GlobalKey(), setupKey = GlobalKey(), sosKey = GlobalKey(), practiceKey = GlobalKey(), navKey = GlobalKey(), segmentKey = GlobalKey();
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
    begin();
  }

  Future<void> begin() async {
    await load();
    await resumeOpenTrip();
    if (!mounted || error != null || tripScreenOpen) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('tour_done') ?? false) return;
    await prefs.setBool('tour_done', true);
    if (mounted && !tripScreenOpen) await guide();
  }

  void show(int t, [int s = 0]) => setState(() { tab = t; side = s; });

  /// Guide: pehli dafa khud, phir upar wale ? se.
  Future<void> guide() async {
    await showTour(context, [
      TourStep(title: 'Nigehban mein khush aamdeed', body: 'Ek minute mein dekhein ke safar kaise shuru hota hai aur khatre mein kya karna hai.', before: () => show(0)),
      if (contacts.isEmpty || !hasPin)
        TourStep(target: setupKey, title: 'Pehle ye do kaam', body: 'Ghar wale ko jorein taake alert kisi tak pohanche, aur PIN rakhein jis se safar khatam hota hai. Ye sirf ek dafa karna hai.'),
      TourStep(target: formKey, title: 'Nikalte waqt safar shuru karein', body: 'Manzil aur waqt chunein. Ghar walon ko raste bhar aap ki jagah dikhegi. Waqt par PIN na dala to alert khud chala jata hai.'),
      TourStep(target: practiceKey, title: '3 tez tap, khamosh alert', body: 'Safar mein screen kaali rehti hai. Khatre mein 3 dafa tez tap karein, samne wale ko pata nahi chalta. Yahan mashq kar lein.'),
      TourStep(target: sosKey, title: 'SOS kabhi bhi', body: 'Safar na chal raha ho tab bhi foran sab ghar walon ko alert, location, photo aur awaaz jati hai.'),
      TourStep(target: segmentKey, title: 'Code kahan se aata hai?', body: '"Mujhe dekhte hain": yahan ghar wale ko add karein, code mile ga, wo unhein bhej dein.\n"Main dekhta hoon": kisi aur ka bheja hua code yahan dalein.', before: () => show(1)),
      TourStep(target: navKey, title: 'Bas, aap tayyar hain', body: 'Settings mein "dabao wala PIN" bhi rakh lein: koi zabardasti PIN mangwaye to safar khatam dikhta hai, lekin alert chala jata hai.', before: () => show(0)),
    ]);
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

  void openContacts() => show(1);

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: Spinner(color: navy)));
    final tabs = [
      SafarTab(home: this),
      AfradTab(home: this),
      SettingsTab(home: this),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Row(children: [Logo(size: 26), SizedBox(width: 9), Text('Nigehban')]),
        actions: [IconButton(tooltip: 'Guide', onPressed: guide, icon: const Icon(Icons.help_outline)), const SizedBox(width: 4)],
      ),
      body: error != null && name.isEmpty
          ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
              const EmptyState(icon: Icons.wifi_off, title: 'Raabta nahi hua', body: 'Internet check karein aur dobara koshish karein.'),
              FilledButton(onPressed: load, child: const Text('Dobara koshish karein')),
            ])))
          : IndexedStack(index: tab, children: tabs),
      bottomNavigationBar: NavigationBar(
        key: navKey,
        selectedIndex: tab,
        onDestinationSelected: (i) => show(i, i == 1 && waiting > 0 ? 1 : side),
        destinations: [
          const NavigationDestination(icon: Icon(Icons.shield_outlined), selectedIcon: Icon(Icons.shield), label: 'Safar'),
          NavigationDestination(
            icon: Badge(isLabelVisible: waiting > 0, label: Text('$waiting'), child: const Icon(Icons.group_outlined)),
            selectedIcon: const Icon(Icons.group),
            label: 'Afrad',
          ),
          const NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

// ---------------- AFRAD ----------------

/// Do alag baatein, do saaf hisse: kaun mujhe dekhta hai, aur main kise dekhta hoon.
class AfradTab extends StatelessWidget {
  const AfradTab({super.key, required this.home});
  final HomePageState home;
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: SizedBox(
            key: home.segmentKey,
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(selectedBackgroundColor: navy, selectedForegroundColor: Colors.white, side: const BorderSide(color: line)),
              segments: const [
                ButtonSegment(value: 0, label: Text('Mujhe dekhte hain')),
                ButtonSegment(value: 1, label: Text('Main dekhta hoon')),
              ],
              selected: {home.side},
              onSelectionChanged: (s) => home.show(1, s.first),
            ),
          ),
        ),
        // Dono zinda rehte hain: alert ki khabar kisi bhi tab par aati rahe.
        Expanded(child: IndexedStack(index: home.side, children: [
          ContactsView(onChanged: home.load),
          PeopleView(onChanged: home.load),
        ])),
      ]);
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
  bool preRecord = false, busy = false, more = false;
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
      if (add) home.openContacts();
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
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w600, letterSpacing: -0.5, color: ink)),
          const SizedBox(height: 16),
          if (open != null) ...[
            Card(
              color: open['status'] == 'emergency' ? danger : navy,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: const Icon(Icons.shield_outlined, color: Colors.white),
                title: Text(open['status'] == 'emergency' ? 'Alert jaari hai' : 'Safar jaari hai',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                subtitle: const Text('Kholein aur PIN se khatam karein', style: TextStyle(color: Colors.white70)),
                trailing: const Icon(Icons.chevron_right, color: Colors.white),
                onTap: () => home.openTrip(open),
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (total == 0 || !home.hasPin) ...[
            Card(
              key: home.setupKey,
              child: Column(children: [
                _Todo(done: total > 0, title: 'Ghar wale ko jorein', body: 'Alert inhi ko jata hai', onTap: home.openContacts),
                const Divider(height: 1),
                _Todo(done: home.hasPin, title: 'Apna PIN rakhein', body: 'Isi se safar khatam hota hai', onTap: home.ensurePin),
              ]),
            ),
            const SizedBox(height: 14),
          ],
          Card(key: home.formKey, child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Kahan ja rahe hain?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Field(controller: destination, label: 'Manzil', hint: 'Ghar, daftar, university', maxLength: 80),
              const SizedBox(height: 18),
              Row(children: [
                const Expanded(child: Text('Kitna waqt lagega?', style: TextStyle(fontWeight: FontWeight.w500))),
                Text('$arrival tak', style: const TextStyle(color: muted, fontSize: 13)),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 4, children: [
                for (final m in const [10, 20, 30, 45, 60])
                  ChoiceChip(
                    label: Text('$m min'),
                    showCheckmark: false,
                    selectedColor: navy,
                    labelStyle: TextStyle(color: minutes.round() == m ? Colors.white : ink, fontWeight: FontWeight.w500),
                    selected: minutes.round() == m,
                    onSelected: (_) => setState(() => minutes = m.toDouble()),
                  ),
              ]),
              if (more) ...[
                const SizedBox(height: 8),
                Slider(value: minutes, min: 5, max: 120, divisions: 23, label: '${minutes.round()} min', activeColor: navy, onChanged: (v) => setState(() => minutes = v)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: preRecord,
                  activeThumbColor: navy,
                  onChanged: (v) => setState(() => preRecord = v),
                  title: const Text('Shuru se recording', style: TextStyle(fontWeight: FontWeight.w500)),
                  subtitle: const Text('Ghar walon ko sirf alert par dikhegi, warna khud mit jayegi.', style: TextStyle(color: muted, fontSize: 13)),
                ),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: muted),
                  onPressed: () => setState(() => more = !more),
                  child: Text(more ? 'Kam dikhayein' : 'Aur waqt ya recording'),
                ),
              ),
              if (error != null) ...[ErrorText(error!), const SizedBox(height: 12)],
              FilledButton(
                onPressed: busy || open != null ? null : start,
                child: busy ? const Spinner() : const Text('Safar shuru karein'),
              ),
              if (total > 0) ...[
                const SizedBox(height: 10),
                Text(linked == 0 ? 'Abhi kisi ghar wale ne code nahi dala' : '$linked ghar wale aap ko dekh rahe honge',
                    textAlign: TextAlign.center, style: TextStyle(color: linked == 0 ? const Color(0xFF8A5300) : muted, fontSize: 13)),
              ],
            ]),
          )),
          const SizedBox(height: 14),
          Card(key: home.sosKey, clipBehavior: Clip.antiAlias, child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: const CircleAvatar(radius: 24, backgroundColor: danger, child: Icon(Icons.sos, color: Colors.white)),
            title: const Text('SOS', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Foran khatra hai? Abhi alert bhejein', style: TextStyle(color: muted, fontSize: 13)),
            trailing: const Icon(Icons.chevron_right, color: muted),
            onTap: busy ? null : sos,
          )),
          const SizedBox(height: 14),
          Card(key: home.practiceKey, clipBehavior: Clip.antiAlias, child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: const CircleAvatar(radius: 24, backgroundColor: Color(0xFFEDEDED), child: Icon(Icons.touch_app_outlined, color: ink)),
            title: const Text('Khamosh alert ki mashq', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Kisi ko alert nahi jata', style: TextStyle(color: muted, fontSize: 13)),
            trailing: const Icon(Icons.chevron_right, color: muted),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const PracticePage())),
          )),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

/// Shuru ka ek kaam: ho gaya to tick, warna dabane par wahin le jata hai.
class _Todo extends StatelessWidget {
  const _Todo({required this.done, required this.title, required this.body, required this.onTap});
  final bool done;
  final String title, body;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(done ? Icons.check_circle : Icons.radio_button_unchecked, color: done ? ok : muted),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
        subtitle: Text(done ? 'Ho gaya' : body, style: const TextStyle(color: muted, fontSize: 13)),
        trailing: done ? null : const Icon(Icons.chevron_right, color: muted),
        onTap: done ? null : onTap,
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
            ListTile(leading: const Icon(Icons.explore_outlined, color: navy), title: const Text('Guide dobara dekhein'), onTap: home.guide),
            const Divider(height: 1),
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
