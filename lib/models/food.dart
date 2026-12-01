class FoodSourceImage {
  const FoodSourceImage({required this.url, required this.attribution});

  final String url;
  final String attribution;
}

class Food {
  final String id;
  final String name;
  final String category;
  final String emoji;
  final String servingLabel; // e.g. "1 cup (100 g)"
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final double sugar;
  final double sodium; // mg
  final List<String> allergens;
  final List<String> dietTags; // vegan, vegetarian, pescatarian
  final String description;
  final bool isVerified;
  final bool isHidden;
  final String? categoryId;
  final String? createdBy;
  final String source;
  final String? externalId;
  final String? imagePath;
  final String? sourceImageUrl;
  final int reactionCount;
  final String? nutritionSourceName;
  final String? nutritionSourceUrl;
  final String? allergenSourceName;
  final String? allergenSourceUrl;
  final DateTime? reviewedAt;
  final Set<String> unavailableNutrients;

  const Food({
    required this.id,
    required this.name,
    required this.category,
    required this.emoji,
    required this.servingLabel,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    this.fiber = 0,
    this.sugar = 0,
    this.sodium = 0,
    this.allergens = const [],
    this.dietTags = const [],
    this.description = '',
    this.isVerified = false,
    this.isHidden = false,
    this.categoryId,
    this.createdBy,
    this.source = 'user',
    this.externalId,
    this.imagePath,
    this.sourceImageUrl,
    this.reactionCount = 0,
    this.nutritionSourceName,
    this.nutritionSourceUrl,
    this.allergenSourceName,
    this.allergenSourceUrl,
    this.reviewedAt,
    this.unavailableNutrients = const {},
  });

  bool isNutrientAvailable(String nutrient) =>
      !unavailableNutrients.contains(nutrient);

  bool get hasIncompleteNutrition => unavailableNutrients.isNotEmpty;

  Food copyWith({
    int? reactionCount,
    String? imagePath,
    String? sourceImageUrl,
  }) => Food(
    id: id,
    name: name,
    category: category,
    categoryId: categoryId,
    emoji: emoji,
    servingLabel: servingLabel,
    calories: calories,
    protein: protein,
    carbs: carbs,
    fat: fat,
    fiber: fiber,
    sugar: sugar,
    sodium: sodium,
    allergens: allergens,
    dietTags: dietTags,
    description: description,
    isVerified: isVerified,
    isHidden: isHidden,
    createdBy: createdBy,
    source: source,
    externalId: externalId,
    imagePath: imagePath ?? this.imagePath,
    sourceImageUrl: sourceImageUrl ?? this.sourceImageUrl,
    reactionCount: reactionCount ?? this.reactionCount,
    nutritionSourceName: nutritionSourceName,
    nutritionSourceUrl: nutritionSourceUrl,
    allergenSourceName: allergenSourceName,
    allergenSourceUrl: allergenSourceUrl,
    reviewedAt: reviewedAt,
    unavailableNutrients: unavailableNutrients,
  );

  factory Food.fromJson(Map<String, dynamic> json) {
    double? number(String key) => (json[key] as num?)?.toDouble();
    final category = json['food_categories'];
    final allergenRows = json['food_allergens'] as List? ?? const [];
    final tagRows = json['food_diet_tags'] as List? ?? const [];
    final allergenValues = json['allergens'] as List? ?? const [];
    final tagValues = json['diet_tags'] as List? ?? const [];
    final unavailable = <String>{
      ...(json['unavailable_nutrients'] as List? ?? const [])
          .whereType<String>(),
      if (json['calories_kcal'] == null) 'calories',
      if (json['protein_g'] == null) 'protein',
      if (json['carbs_g'] == null) 'carbs',
      if (json['fat_g'] == null) 'fat',
      if (json['fiber_g'] == null) 'fiber',
      if (json['sugar_g'] == null) 'sugar',
      if (json['sodium_mg'] == null) 'sodium',
    };
    return Food(
      id: json['id'] as String,
      name: json['name'] as String,
      category: category is Map
          ? category['display_name'] as String? ?? 'Custom'
          : json['category'] as String? ?? 'Custom',
      categoryId: json['category_id'] as String?,
      emoji: json['emoji'] as String? ?? '🍽️',
      servingLabel: json['serving_label'] as String? ?? '100 g',
      calories: number('calories_kcal') ?? 0,
      protein: number('protein_g') ?? 0,
      carbs: number('carbs_g') ?? 0,
      fat: number('fat_g') ?? 0,
      fiber: number('fiber_g') ?? 0,
      sugar: number('sugar_g') ?? 0,
      sodium: number('sodium_mg') ?? 0,
      description: json['description'] as String? ?? '',
      allergens: allergenRows.isNotEmpty
          ? allergenRows
                .map(
                  (item) =>
                      ((item as Map)['allergens'] as Map?)?['code'] as String?,
                )
                .whereType<String>()
                .toList()
          : allergenValues.whereType<String>().toList(),
      dietTags: tagRows.isNotEmpty
          ? tagRows
                .map((item) => (item as Map)['diet_tag_code'] as String?)
                .whereType<String>()
                .toList()
          : tagValues.whereType<String>().toList(),
      isVerified: json['is_verified'] as bool? ?? false,
      isHidden: json['is_hidden'] as bool? ?? false,
      createdBy:
          json['created_by'] as String? ??
          json['created_by_user_id'] as String?,
      source: json['source'] as String? ?? 'user',
      externalId: json['external_id'] as String?,
      imagePath: json['image_path'] as String?,
      sourceImageUrl: json['source_image_url'] as String?,
      reactionCount: (json['reaction_count'] as num?)?.toInt() ?? 0,
      nutritionSourceName: json['nutrition_source_name'] as String?,
      nutritionSourceUrl: json['nutrition_source_url'] as String?,
      allergenSourceName: json['allergen_source_name'] as String?,
      allergenSourceUrl: json['allergen_source_url'] as String?,
      reviewedAt: DateTime.tryParse(json['reviewed_at'] as String? ?? ''),
      unavailableNutrients: unavailable,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'category_id': categoryId,
    'serving_label': servingLabel,
    'calories_kcal': isNutrientAvailable('calories') ? calories : null,
    'protein_g': isNutrientAvailable('protein') ? protein : null,
    'carbs_g': isNutrientAvailable('carbs') ? carbs : null,
    'fat_g': isNutrientAvailable('fat') ? fat : null,
    'fiber_g': isNutrientAvailable('fiber') ? fiber : null,
    'sugar_g': isNutrientAvailable('sugar') ? sugar : null,
    'sodium_mg': isNutrientAvailable('sodium') ? sodium : null,
    'description': description,
    'allergens': allergens,
    'diet_tags': dietTags,
    'emoji': emoji,
    'reaction_count': reactionCount,
    'is_verified': isVerified,
    'is_hidden': isHidden,
    'created_by': createdBy,
    'source': source,
    'external_id': externalId,
    'image_path': imagePath,
    'source_image_url': sourceImageUrl,
    'nutrition_source_name': nutritionSourceName,
    'nutrition_source_url': nutritionSourceUrl,
    'allergen_source_name': allergenSourceName,
    'allergen_source_url': allergenSourceUrl,
    'reviewed_at': reviewedAt?.toIso8601String(),
    'unavailable_nutrients': unavailableNutrients.toList(),
  };

  String formattedNutrient(
    String nutrient, {
    required int decimalPlaces,
    required String unit,
  }) {
    if (!isNutrientAvailable(nutrient)) return 'Not available';
    final value = switch (nutrient) {
      'calories' => calories,
      'protein' => protein,
      'carbs' => carbs,
      'fat' => fat,
      'fiber' => fiber,
      'sugar' => sugar,
      'sodium' => sodium,
      _ => throw ArgumentError.value(nutrient, 'nutrient'),
    };
    return '${value.toStringAsFixed(decimalPlaces)} $unit';
  }

  /// Simple, rule-based indicators. Not "good/bad" — just what stands out.
  List<FoodIndicator> get indicators {
    final list = <FoodIndicator>[];
    if (isNutrientAvailable('protein') && protein >= 12) {
      list.add(FoodIndicator('High protein', true));
    }
    if (isNutrientAvailable('fiber') && fiber >= 4) {
      list.add(FoodIndicator('Good fiber', true));
    }
    if (isNutrientAvailable('sugar') && sugar >= 10) {
      list.add(FoodIndicator('High sugar', false));
    }
    if (isNutrientAvailable('sodium') && sodium >= 400) {
      list.add(FoodIndicator('High sodium', false));
    }
    if (isNutrientAvailable('fat') && fat >= 15) {
      list.add(FoodIndicator('High fat', false));
    }
    return list;
  }
}

class FoodIndicator {
  final String label;
  final bool positive;
  final String explanation;

  FoodIndicator(this.label, this.positive)
    : explanation = switch (label) {
        'High protein' => 'This serving provides at least 12 g of protein, which contributes to your daily protein target.',
        'Good fiber' => 'This serving provides at least 4 g of fiber, which contributes to your daily fiber intake.',
        'High sugar' => 'This serving contains at least 10 g of sugar. Compare serving sizes and choose what fits your needs.',
        'High sodium' => 'This serving contains at least 400 mg of sodium. Consider your overall sodium intake for the day.',
        'High fat' => 'This serving contains at least 15 g of fat. Fat is an essential nutrient; this indicator describes the amount, not whether the food is good or bad.',
        _ => 'A nutrition value that stands out for this serving.',
      };
}
