enum DailyTargetNutrient {
  calories('Calories', 'calories', 'kcal'),
  protein('Protein', 'protein', 'g'),
  carbs('Carbohydrates', 'carbs', 'g'),
  fat('Fat', 'fat', 'g');

  const DailyTargetNutrient(this.label, this.key, this.unit);

  final String label;
  final String key;
  final String unit;

  String get guidance => switch (this) {
    calories => 'One day above a tracking estimate does not by itself indicate a health problem; patterns over time are more useful.',
    protein =>
      'This personal target is an estimate, not a medical upper limit.',
    carbs =>
      'Carbohydrate needs vary; this target is a guide, not a safety cutoff.',
    fat => 'Dietary fat is essential; being over this target alone does not indicate harm.',
  };
}

class DailyTargetExceedance {
  const DailyTargetExceedance({
    required this.nutrient,
    required this.amount,
    required this.target,
  });

  final DailyTargetNutrient nutrient;
  final double amount;
  final double target;

  double get excess => amount - target;

  String get message {
    final decimalPlaces = nutrient == DailyTargetNutrient.calories ? 0 : 1;
    return '${nutrient.label}: ${amount.toStringAsFixed(decimalPlaces)} '
        '${nutrient.unit} (${excess.toStringAsFixed(decimalPlaces)} '
        '${nutrient.unit} over target of '
        '${target.toStringAsFixed(decimalPlaces)} ${nutrient.unit}). '
        '${nutrient.guidance}';
  }
}

List<DailyTargetExceedance> findDailyTargetExceedances({
  required double calories,
  required double calorieTarget,
  required double protein,
  required double proteinTarget,
  required double carbs,
  required double carbsTarget,
  required double fat,
  required double fatTarget,
  Set<DailyTargetNutrient>? available,
}) {
  final exceedances = <DailyTargetExceedance>[];

  void add(DailyTargetNutrient nutrient, double amount, double target) {
    if ((available == null || available.contains(nutrient)) &&
        amount > target) {
      exceedances.add(
        DailyTargetExceedance(
          nutrient: nutrient,
          amount: amount,
          target: target,
        ),
      );
    }
  }

  add(DailyTargetNutrient.calories, calories, calorieTarget);
  add(DailyTargetNutrient.protein, protein, proteinTarget);
  add(DailyTargetNutrient.carbs, carbs, carbsTarget);
  add(DailyTargetNutrient.fat, fat, fatTarget);
  return exceedances;
}
