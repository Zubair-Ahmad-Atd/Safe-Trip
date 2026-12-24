import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud.dart';
import 'config.dart';
import 'home.dart';
import 'login.dart';
import 'notify.dart';
import 'onboarding.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  if (configured) await connect();
  await initNotify();
  runApp(NigehbanApp(seenIntro: prefs.getBool('intro_done') ?? false));
}

class NigehbanApp extends StatefulWidget {
  const NigehbanApp({super.key, this.seenIntro = true});
  final bool seenIntro;
  @override
  State<NigehbanApp> createState() => _NigehbanAppState();
}

class _NigehbanAppState extends State<NigehbanApp> {
  late bool seenIntro = widget.seenIntro;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nigehban',
        debugShowCheckedModeBanner: false,
        theme: nigehbanTheme(),
        home: !configured
            ? const NotConfigured()
            : !seenIntro
                ? Onboarding(onDone: () => setState(() => seenIntro = true))
                : StreamBuilder<AuthState>(
                    stream: cloud.auth.onAuthStateChange,
                    builder: (_, _) {
                      final user = cloud.auth.currentUser;
                      return user == null ? const LoginPage() : HomePage(key: ValueKey(user.id));
                    },
                  ),
      );
}

/// Sirf ghalat build par dikhta hai (env.json ke baghair). Asli users ko kabhi nahi.
class NotConfigured extends StatelessWidget {
  const NotConfigured({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
        backgroundColor: navy,
        body: Center(child: Padding(
          padding: EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Logo(size: 72, onDark: true),
            SizedBox(height: 20),
            Text('Ye build adhoori hai', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
            SizedBox(height: 8),
            Text('App ko --dart-define-from-file=env.json ke saath dobara build karein.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
          ]),
        )),
      );
}
