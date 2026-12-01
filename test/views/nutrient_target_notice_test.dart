import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/views/widgets/common_widgets.dart';

void main() {
  testWidgets('shows contextual messages for nutrients above target', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NutrientTargetNotice(
            periodLabel: "Today's intake",
            calories: 2100,
            calorieTarget: 2000,
            protein: 110,
            proteinTarget: 100,
            carbs: 270,
            carbsTarget: 250,
            fat: 70,
            fatTarget: 65,
          ),
        ),
      ),
    );

    expect(
      find.textContaining('100 kcal over target of 2000 kcal'),
      findsOneWidget,
    );
    expect(
      find.textContaining('10.0 g over target of 100.0 g'),
      findsOneWidget,
    );
    expect(
      find.textContaining('20.0 g over target of 250.0 g'),
      findsOneWidget,
    );
    expect(find.textContaining('5.0 g over target of 65.0 g'), findsOneWidget);
    expect(
      find.textContaining('Targets are estimates, not medical limits.'),
      findsOneWidget,
    );
  });

  testWidgets('does not warn when intake is at or below targets', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: NutrientTargetNotice(
            periodLabel: "Today's intake",
            calories: 2000,
            calorieTarget: 2000,
            protein: 90,
            proteinTarget: 100,
            carbs: 250,
            carbsTarget: 250,
            fat: 65,
            fatTarget: 65,
          ),
        ),
      ),
    );

    expect(
      find.textContaining('above one or more daily targets'),
      findsNothing,
    );
    expect(find.byIcon(Icons.info_outline), findsNothing);
  });
}
