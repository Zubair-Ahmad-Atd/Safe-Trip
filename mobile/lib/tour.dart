import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Guide ka ek qadam. [target] na ho to paighaam beech mein aata hai.
class TourStep {
  const TourStep({this.target, required this.title, required this.body, this.before});
  final GlobalKey? target;
  final String title, body;
  final VoidCallback? before;
}

Future<void> showTour(BuildContext context, List<TourStep> steps) => Navigator.of(context).push(PageRouteBuilder<void>(
      opaque: false,
      pageBuilder: (_, _, _) => TourPage(steps: steps),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    ));

/// Screen dhundli hoti hai, sirf wo hissa roshan rehta hai jis ki baat ho rahi hai.
class TourPage extends StatefulWidget {
  const TourPage({super.key, required this.steps});
  final List<TourStep> steps;
  @override
  State<TourPage> createState() => _TourPageState();
}

class _TourPageState extends State<TourPage> {
  int i = 0;
  Rect? hole;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => go(0));
  }

  Future<void> go(int n) async {
    final step = widget.steps[n];
    setState(() { i = n; hole = null; });
    step.before?.call();
    // Tab badle to uska hissa ban jaye, phir us tak scroll karein.
    await Future<void>.delayed(const Duration(milliseconds: 120));
    final target = step.target?.currentContext;
    if (target == null || !target.mounted) return;
    await Scrollable.ensureVisible(target, alignment: 0.3, duration: const Duration(milliseconds: 220));
    if (!mounted || !target.mounted || i != n) return;
    final box = target.findRenderObject();
    if (box is RenderBox && box.hasSize) {
      setState(() => hole = (box.localToGlobal(Offset.zero) & box.size).inflate(6));
    }
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[i];
    final last = i == widget.steps.length - 1;
    final screen = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context);
    final h = hole;
    double? top, bottom;
    if (h != null) {
      if (screen.height - h.bottom - safe.bottom > 230) {
        top = h.bottom + 14;
      } else if (h.top - safe.top > 230) {
        bottom = screen.height - h.top + 14;
      } else {
        bottom = safe.bottom + 20;
      }
    }

    final card = Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(step.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: ink)),
          const SizedBox(height: 6),
          Text(step.body, style: const TextStyle(fontSize: 14.5, height: 1.45, color: muted)),
          const SizedBox(height: 10),
          Row(children: [
            Text('${i + 1} / ${widget.steps.length}', style: const TextStyle(fontSize: 13, color: muted)),
            const Spacer(),
            if (!last) TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Chhorein')),
            const SizedBox(width: 6),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(84, 42)),
              onPressed: last ? () => Navigator.of(context).pop() : () => go(i + 1),
              child: Text(last ? 'Samajh gaya' : 'Aage'),
            ),
          ]),
        ]),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(children: [
        Positioned.fill(child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {},
          child: CustomPaint(painter: _HolePainter(h)),
        )),
        if (h == null)
          Center(child: Padding(padding: const EdgeInsets.all(20), child: card))
        else
          Positioned(left: 16, right: 16, top: top, bottom: bottom, child: card),
      ]),
    );
  }
}

class _HolePainter extends CustomPainter {
  _HolePainter(this.hole);
  final Rect? hole;
  @override
  void paint(Canvas canvas, Size size) {
    final all = Path()..addRect(Offset.zero & size);
    final dim = Paint()..color = const Color(0xA6000000);
    final h = hole;
    if (h == null) return canvas.drawPath(all, dim);
    final r = RRect.fromRectAndRadius(h, const Radius.circular(16));
    canvas.drawPath(Path.combine(PathOperation.difference, all, Path()..addRRect(r)), dim);
    canvas.drawRRect(r, Paint()..color = amber..style = PaintingStyle.stroke..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_HolePainter old) => old.hole != hole;
}
