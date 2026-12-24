import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notify.dart';
import 'theme.dart';

class _Slide {
  const _Slide(this.icon, this.title, this.body);
  final IconData icon;
  final String title, body;
}

const _slides = [
  _Slide(Icons.route, 'Har safar par nazar',
      'Nikalte waqt safar shuru karein. Aap ke nigehban ko aap ki live location milti rehti hai, aur pohanch kar aap PIN se safar band karte hain.'),
  _Slide(Icons.touch_app, 'Khamosh alert',
      'Khatre mein screen par 3 tez tap, SOS button, ya dabao wala PIN. Kisi ko pata nahi chalta, aur ghar walon ko foran khabar ho jati hai.'),
  _Slide(Icons.cloud_done, 'Saboot mehfooz',
      'Alert par photo, awaaz aur location foran cloud par chali jati hain. Phone chhin bhi jaye ya band ho jaye, saboot ghar walon tak pohanch chuka hota hai.'),
];

/// Pehli dafa khulne par 3 screens, aur aakhir mein notification ki ijazat.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final pager = PageController();
  int page = 0;

  Future<void> finish() async {
    await askNotifyPermission();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('intro_done', true);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final last = page == _slides.length - 1;
    return Scaffold(
      backgroundColor: navy,
      body: SafeArea(
        child: Column(children: [
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(onPressed: finish, child: const Text('Chhorein', style: TextStyle(color: Colors.white70))),
          ),
          const Logo(size: 64, onDark: true),
          Expanded(
            child: PageView.builder(
              controller: pager,
              itemCount: _slides.length,
              onPageChanged: (i) => setState(() => page = i),
              itemBuilder: (_, i) {
                final s = _slides[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 32),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(
                      height: 120, width: 120,
                      decoration: BoxDecoration(color: amber.withValues(alpha: 0.14), shape: BoxShape.circle),
                      child: Icon(s.icon, size: 56, color: amber),
                    ),
                    const SizedBox(height: 32),
                    Text(s.title, textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 14),
                    Text(s.body, textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white70, fontSize: 16, height: 1.5)),
                  ]),
                );
              },
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _slides.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 4),
                height: 8, width: i == page ? 24 : 8,
                decoration: BoxDecoration(color: i == page ? amber : Colors.white24, borderRadius: BorderRadius.circular(99)),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: amber, foregroundColor: navy),
              onPressed: last ? finish : () => pager.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
              child: Text(last ? 'Shuru karein' : 'Aage'),
            ),
          ),
        ]),
      ),
    );
  }
}
