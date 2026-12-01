import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/models/food.dart';
import 'package:foodtrack/models/food_reaction.dart';

void main() {
  test('Food JSON round trip preserves source and nutrition metadata', () {
    final food = Food.fromJson({
      'id': 'food-id',
      'name': 'Oat drink',
      'category_id': 'category-id',
      'food_categories': {'display_name': 'Dairy alternatives'},
      'serving_label': '100 g',
      'calories_kcal': 45,
      'protein_g': null,
      'carbs_g': 6,
      'fat_g': 1.5,
      'fiber_g': null,
      'sugar_g': 3,
      'sodium_mg': 30,
      'is_verified': false,
      'is_hidden': false,
      'created_by': null,
      'source': 'openfoodfacts',
      'external_id': 'barcode-1',
      'image_path': 'user-id/food-id/photo.jpg',
      'source_image_url':
          'https://images.openfoodfacts.org/images/products/front.jpg',
    });

    expect(food.source, 'openfoodfacts');
    expect(food.externalId, 'barcode-1');
    expect(food.category, 'Dairy alternatives');
    expect(food.isNutrientAvailable('protein'), isFalse);
    expect(food.toJson()['external_id'], 'barcode-1');
    expect(food.imagePath, 'user-id/food-id/photo.jpg');
    expect(
      food.sourceImageUrl,
      'https://images.openfoodfacts.org/images/products/front.jpg',
    );
    expect(food.toJson()['protein_g'], isNull);
    final roundTrip = Food.fromJson(food.toJson());
    expect(roundTrip.category, food.category);
    expect(roundTrip.source, food.source);
    expect(roundTrip.imagePath, food.imagePath);
    expect(roundTrip.sourceImageUrl, food.sourceImageUrl);
    expect(roundTrip.isNutrientAvailable('protein'), isFalse);
  });

  test('FoodReaction serializes its unique user/food reaction', () {
    final reaction = FoodReaction(
      userId: 'user-id',
      foodId: 'food-id',
      reaction: 'helpful',
      createdAt: DateTime.utc(2026, 11, 19),
    );

    expect(FoodReaction.fromJson(reaction.toJson()).reaction, 'helpful');
    expect(reaction.toJson()['user_id'], 'user-id');
  });
}
