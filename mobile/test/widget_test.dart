import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nigehban/main.dart';
import 'package:nigehban/onboarding.dart';
import 'package:nigehban/practice.dart';
import 'package:nigehban/tour.dart';

void main() {
  testWidgets('env ke baghair build user se koi key nahi maangti', (tester) async {
    await tester.pumpWidget(const NigehbanApp());
    expect(find.text('Ye build adhoori hai'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('onboarding 3 screens dikhata hai', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Onboarding(onDone: () {})));
    expect(find.text('Har safar par nazar'), findsOneWidget);
    await tester.tap(find.text('Aage'));
    await tester.pumpAndSettle();
    expect(find.text('Khamosh alert'), findsOneWidget);
    await tester.tap(find.text('Aage'));
    await tester.pumpAndSettle();
    expect(find.text('Shuru karein'), findsOneWidget);
  });

  testWidgets('mashq: 3 tez tap pehchan leta hai', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PracticePage()));
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(const Offset(200, 500));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Bilkul sahi'), findsOneWidget);
  });

  testWidgets('guide qadam qadam aage barhta hai', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: TourPage(steps: [
      TourStep(title: 'Pehla', body: 'a'),
      TourStep(title: 'Doosra', body: 'b'),
    ])));
    await tester.pumpAndSettle();
    expect(find.text('Pehla'), findsOneWidget);
    await tester.tap(find.text('Aage'));
    await tester.pumpAndSettle();
    expect(find.text('Samajh gaya'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200)); // guide ka apna timer khatam ho
  });
}
