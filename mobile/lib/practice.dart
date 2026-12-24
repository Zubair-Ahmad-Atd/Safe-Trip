import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Kaali screen ki mashq. Cloud se koi raabta nahi, kisi ko alert nahi jata.
class PracticePage extends StatefulWidget {
  const PracticePage({super.key});
  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  final List<DateTime> taps = [];
  int step = 0; // 0: teen tap, 1: daba kar rakhna, 2: mukammal

  void tap() {
    if (step != 0) return;
    final now = DateTime.now();
    taps
      ..removeWhere((t) => now.difference(t) > const Duration(milliseconds: 1200))
      ..add(now);
    if (taps.length >= 3) {
      HapticFeedback.heavyImpact();
      step = 1;
    }
    setState(() {});
  }

  void hold() {
    if (step != 1) return;
    HapticFeedback.mediumImpact();
    setState(() => step = 2);
  }

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (step) {
      0 => ('3 dafa tez tap karein', 'Asli safar mein screen aisi hi kaali rehti hai. Ye sirf mashq hai, kisi ko alert nahi jayega.'),
      1 => ('Bilkul sahi', 'Asli safar mein ghar walon ko ab alert chala jata, aur phone photo aur awaaz bhejna shuru kar deta.\n\nAb screen ko daba kar rakhein.'),
      _ => ('Bas itna hi', 'Yahan asli safar mein PIN poocha jata hai. Sahi PIN se safar khatam, dabao wale PIN se khamosh alert.'),
    };
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: tap,
        onLongPress: hold,
        child: SafeArea(child: Stack(children: [
          Align(
            alignment: Alignment.topRight,
            child: TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Band karein', style: TextStyle(color: Colors.white70))),
          ),
          Center(child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(step == 0 ? Icons.touch_app_outlined : step == 1 ? Icons.pan_tool_alt_outlined : Icons.check_circle_outline, size: 44, color: amber),
              const SizedBox(height: 20),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              Text(body, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFB3B3B3), fontSize: 15.5, height: 1.5)),
              if (step == 0) ...[
                const SizedBox(height: 24),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < 3; i++)
                    Container(
                      margin: const EdgeInsets.all(5), height: 10, width: 10,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: i < taps.length ? amber : const Color(0xFF3A3A3A)),
                    ),
                ]),
              ],
              if (step == 2) ...[
                const SizedBox(height: 28),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Samajh gaya'),
                ),
              ],
            ]),
          )),
        ])),
      ),
    );
  }
}
