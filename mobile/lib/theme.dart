import 'package:material_ui/material_ui.dart';

/// Naam purana hai, rang ab neutral kaala hai (web ke saath ek jaisa).
const navy = Color(0xFF171717);
const navySoft = Color(0xFF2B2B2B);
const amber = Color(0xFFF5A623);
const danger = Color(0xFFD93036);
const ok = Color(0xFF0B7A53);
const paper = Color(0xFFFAFAFA);
const ink = Color(0xFF171717);
const muted = Color(0xFF5C5C5C);
const line = Color(0xFFE6E6E6);

ThemeData nigehbanTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: navy,
    primary: navy,
    secondary: amber,
    error: danger,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
    fontFamily: 'Geist',
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      shape: Border(bottom: BorderSide(color: line)),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(fontFamily: 'Geist', fontSize: 18, fontWeight: FontWeight.w600, color: ink),
    ),
    textTheme: const TextTheme(
      headlineMedium: TextStyle(fontWeight: FontWeight.w700, color: ink),
      titleLarge: TextStyle(fontWeight: FontWeight.w600, color: ink),
      titleMedium: TextStyle(fontWeight: FontWeight.w600, color: ink),
      bodyMedium: TextStyle(color: ink),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD4D4D4))),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFD4D4D4))),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: navy, width: 2)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        textStyle: const TextStyle(fontFamily: 'Geist', fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: navy,
        minimumSize: const Size.fromHeight(52),
        side: const BorderSide(color: line),
        textStyle: const TextStyle(fontFamily: 'Geist', fontSize: 16, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: line)),
      margin: EdgeInsets.zero,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Color(0xFFEDEDED),
      elevation: 0,
    ),
    dividerTheme: const DividerThemeData(color: line, space: 1),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

/// Nigehban ka logo: shield + aankh.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 72, this.onDark = false});
  final double size;
  final bool onDark;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _LogoPainter(onDark));
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.onDark);
  final bool onDark;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width, m = s / 2, w = s * 0.46;
    final shield = Path();
    final top = m - w * 0.95, bot = m + w * 1.05;
    shield.moveTo(m, top);
    shield.lineTo(m + w, top + w * 0.45);
    shield.lineTo(m + w, m + w * 0.15);
    shield.lineTo(m, bot);
    shield.lineTo(m - w, m + w * 0.15);
    shield.lineTo(m - w, top + w * 0.45);
    shield.close();
    canvas.drawPath(shield, Paint()..color = amber..style = PaintingStyle.stroke..strokeWidth = s * 0.075..strokeJoin = StrokeJoin.round);
    final cx = m, cy = m - w * 0.02, ew = w * 0.9, eh = w * 0.52;
    final eye = Path()
      ..moveTo(cx - ew / 2, cy)
      ..quadraticBezierTo(cx, cy - eh, cx + ew / 2, cy)
      ..quadraticBezierTo(cx, cy + eh, cx - ew / 2, cy);
    canvas.drawPath(eye, Paint()..color = (onDark ? Colors.white : navy)..style = PaintingStyle.stroke..strokeWidth = s * 0.05..strokeJoin = StrokeJoin.round);
    canvas.drawCircle(Offset(cx, cy), eh * 0.5, Paint()..color = amber);
    canvas.drawCircle(Offset(cx, cy), eh * 0.22, Paint()..color = onDark ? navy : Colors.white);
  }

  @override
  bool shouldRepaint(_) => false;
}
