import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/data/food_repository.dart';
import 'package:foodtrack/data/meal_repository.dart';
import 'package:foodtrack/models/daily_nutrition.dart';
import 'package:foodtrack/models/food.dart';
import 'package:foodtrack/models/meal_entry.dart';
import 'package:foodtrack/viewmodels/diary_viewmodel.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MealRepositoryFake implements MealRepository {
  _MealRepositoryFake(
    this.currentUserId, {
    this.failFoodFrequencies = false,
    this.failMealLoads = false,
  });

  final String? Function() currentUserId;
  final bool failFoodFrequencies;
  bool failMealLoads;
  final Map<String, List<MealEntry>> entriesByUser = {};
  final removeRequests = <Completer<void>>[];
  final removedUserIds = <String>[];

  @override
  Future<List<MealEntry>> loadToday(String timezone) async {
    if (failMealLoads) throw StateError('Meal query failed');
    return entriesByUser[currentUserId()] ?? [];
  }

  @override
  Future<List<DailyNutrition>> loadNutritionSummary({
    required String timezone,
    required int days,
  }) async => [];

  @override
  Future<List<FoodFrequency>> loadFoodFrequencies({
    required String timezone,
    required int days,
  }) async {
    if (failFoodFrequencies) {
      throw StateError('Frequency query failed');
    }
    return [];
  }

  @override
  Future<void> remove(String id, {required String userId}) {
    removedUserIds.add(userId);
    final request = Completer<void>();
    removeRequests.add(request);
    return request.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FoodRepositoryFake implements FoodRepository {
  _FoodRepositoryFake({this.failFavorites = false});

  final bool failFavorites;

  @override
  Future<List<Food>> loadFavorites() async {
    if (failFavorites) throw StateError('Favorites query failed');
    return [];
  }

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

MealEntry _entry(String id) => MealEntry(
  id: id,
  food: _food('$id-food'),
  type: MealType.lunch,
  servings: 1,
  date: DateTime(2026, 10, 30),
);

Future<void> _settleLoads() async {
  await Future<void>.delayed(Duration.zero);
  await Future<void>.delayed(Duration.zero);
}

void main() {
  test('loads meals even when the favorites query fails', () async {
    const userId = 'account-a';
    final meals = _MealRepositoryFake(() => userId)
      ..entriesByUser[userId] = [_entry('meal-a')];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final viewModel = DiaryViewModel(
      meals,
      _FoodRepositoryFake(failFavorites: true),
      client,
    )..setUserId(userId);

    await _settleLoads();

    expect(viewModel.entries.map((entry) => entry.id), ['meal-a']);
    expect(viewModel.error, isNull);
    expect(viewModel.favoritesError, contains('Unable to load'));

    viewModel.dispose();
    client.dispose();
  });

  test('retry reloads meals and clears the error after recovery', () async {
    const userId = 'account-a';
    final meals = _MealRepositoryFake(() => userId, failMealLoads: true)
      ..entriesByUser[userId] = [_entry('meal-a')];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final viewModel = DiaryViewModel(meals, _FoodRepositoryFake(), client)
      ..setUserId(userId);

    await _settleLoads();
    expect(viewModel.error, contains('Unable to load'));

    meals.failMealLoads = false;
    await viewModel.load();
    await _settleLoads();

    expect(viewModel.entries.map((entry) => entry.id), ['meal-a']);
    expect(viewModel.error, isNull);

    viewModel.dispose();
    client.dispose();
  });

  test('report remains available when food frequency loading fails', () async {
    const userId = 'account-a';
    final meals = _MealRepositoryFake(() => userId, failFoodFrequencies: true);
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final viewModel = DiaryViewModel(meals, _FoodRepositoryFake(), client)
      ..setUserId(userId);

    await _settleLoads();
    expect(viewModel.reportError, isNull);
    expect(viewModel.foodFrequenciesError, contains('Unable to load'));
    expect(viewModel.reportLoading, isFalse);

    viewModel.dispose();
    client.dispose();
  });

  test(
    'does not restore a removed meal into another account after failure',
    () async {
      var activeUserId = 'account-a';
      final meals = _MealRepositoryFake(() => activeUserId)
        ..entriesByUser['account-a'] = [_entry('meal-a')]
        ..entriesByUser['account-b'] = [];
      final client = SupabaseClient(
        'https://example.supabase.co',
        'test-anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );
      final viewModel = DiaryViewModel(
        meals,
        _FoodRepositoryFake(),
        client,
        currentUserId: () => activeUserId,
      );

      viewModel.setUserId('account-a');
      await _settleLoads();
      expect(viewModel.entries.map((entry) => entry.id), ['meal-a']);

      final removeResult = viewModel.remove('meal-a');
      expect(viewModel.entries, isEmpty);
      expect(meals.removedUserIds, ['account-a']);

      activeUserId = 'account-b';
      viewModel.setUserId('account-b');
      await _settleLoads();
      meals.removeRequests.single.completeError(StateError('Delete failed'));
      expect(await removeResult, isFalse);

      expect(viewModel.entries, isEmpty);
      viewModel.dispose();
      client.dispose();
    },
  );

  test('restores a removed meal after a same-account delete failure', () async {
    var activeUserId = 'account-a';
    final meals = _MealRepositoryFake(() => activeUserId)
      ..entriesByUser['account-a'] = [_entry('meal-a')];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final viewModel = DiaryViewModel(
      meals,
      _FoodRepositoryFake(),
      client,
      currentUserId: () => activeUserId,
    );

    viewModel.setUserId('account-a');
    await _settleLoads();
    final removeResult = viewModel.remove('meal-a');
    meals.removeRequests.single.completeError(StateError('Delete failed'));

    expect(await removeResult, isFalse);
    expect(viewModel.entries.map((entry) => entry.id), ['meal-a']);
    viewModel.dispose();
    client.dispose();
  });
}
