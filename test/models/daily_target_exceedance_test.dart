import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/models/daily_target_exceedance.dart';

void main() {
  const baseline = {
    'calories': 1900.0,
    'calorieTarget': 2000.0,
    'protein': 90.0,
    'proteinTarget': 100.0,
    'carbs': 240.0,
    'carbsTarget': 250.0,
    'fat': 60.0,
    'fatTarget': 65.0,
  };

  test('returns only nutrients that are above their target', () {
    final exceedances = findDailyTargetExceedances(
      calories: 2100,
      calorieTarget: baseline['calorieTarget']!,
      protein: 100,
      proteinTarget: baseline['proteinTarget']!,
      carbs: 251,
      carbsTarget: baseline['carbsTarget']!,
      fat: 65,
      fatTarget: baseline['fatTarget']!,
    );

    expect(exceedances, hasLength(2));
    expect(exceedances[0].nutrient, DailyTargetNutrient.calories);
    expect(exceedances[0].message, contains('100 kcal over target'));
    expect(exceedances[1].nutrient, DailyTargetNutrient.carbs);
  });

  test('includes targets already exceeded by the projected total', () {
    final exceedances = findDailyTargetExceedances(
      calories: 2200,
      calorieTarget: baseline['calorieTarget']!,
      protein: 90,
      proteinTarget: baseline['proteinTarget']!,
      carbs: 240,
      carbsTarget: baseline['carbsTarget']!,
      fat: 60,
      fatTarget: baseline['fatTarget']!,
    );

    expect(exceedances, hasLength(1));
    expect(exceedances.single.message, contains('200 kcal over target'));
  });

  test('omits nutrients with unavailable values', () {
    final exceedances = findDailyTargetExceedances(
      calories: 2100,
      calorieTarget: 2000,
      protein: 110,
      proteinTarget: 100,
      carbs: 260,
      carbsTarget: 250,
      fat: 70,
      fatTarget: 65,
      available: {DailyTargetNutrient.calories},
    );

    expect(exceedances, hasLength(1));
    expect(exceedances.single.nutrient, DailyTargetNutrient.calories);
  });
}
