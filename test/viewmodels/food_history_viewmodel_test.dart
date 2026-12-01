import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/data/food_repository.dart';
import 'package:foodtrack/data/meal_repository.dart';
import 'package:foodtrack/models/food.dart';
import 'package:foodtrack/models/meal_entry.dart';
import 'package:foodtrack/viewmodels/food_history_viewmodel.dart';

class _MealRepositoryFake implements MealRepository {
  _MealRepositoryFake(this.entries);

  final List<MealEntry> entries;
  final offsets = <int>[];

  @override
  Future<List<MealEntry>> loadHistory({
    required String userId,
    int offset = 0,
    int limit = 50,
  }) async {
    offsets.add(offset);
    return entries.skip(offset).take(limit).toList();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FoodRepositoryFake implements FoodRepository {
  _FoodRepositoryFake(this.favorites);

  final List<Food> favorites;

  @override
  Future<List<Food>> loadFavorites() async => favorites;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Food _food(String id) => Food(
  id: id,
  name: id,
  category: 'Test',
  emoji: '🍽️',
  servingLabel: '1 serving',
  calories: 100,
  protein: 10,
  carbs: 10,
  fat: 5,
);

MealEntry _entry(int index) => MealEntry(
  id: 'entry-$index',
  food: _food('food-$index'),
  type: MealType.lunch,
  servings: 1,
  date: DateTime.utc(2026, 11, 20),
);

void main() {
  test(
    'loads logged and liked foods and paginates older log entries',
    () async {
      final meals = _MealRepositoryFake(
        List.generate(FoodHistoryViewModel.pageSize + 1, _entry),
      );
      final favorite = _food('favorite-food');
      final history = FoodHistoryViewModel(
        meals,
        _FoodRepositoryFake([favorite]),
      )..setUserId('account-a');

      await history.load();
      expect(history.loggedFoods, hasLength(FoodHistoryViewModel.pageSize));
      expect(history.likedFoods.single.id, favorite.id);
      expect(history.hasMore, isTrue);

      await history.loadMore();
      expect(history.loggedFoods, hasLength(FoodHistoryViewModel.pageSize + 1));
      expect(history.hasMore, isFalse);
      expect(meals.offsets, [0, FoodHistoryViewModel.pageSize]);

      history.dispose();
    },
  );
}
