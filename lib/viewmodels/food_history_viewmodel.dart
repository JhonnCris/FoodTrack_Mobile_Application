import 'package:flutter/foundation.dart';

import '../data/food_repository.dart';
import '../data/meal_repository.dart';
import '../models/food.dart';
import '../models/meal_entry.dart';

class FoodHistoryViewModel extends ChangeNotifier {
  FoodHistoryViewModel(this._meals, this._foods);

  static const pageSize = 50;
  final MealRepository _meals;
  final FoodRepository _foods;

  String? _userId;
  int _generation = 0;
  int _offset = 0;
  bool loading = false;
  bool loadingMore = false;
  bool hasMore = false;
  String? error;
  List<MealEntry> _loggedFoods = [];
  List<Food> _likedFoods = [];

  List<MealEntry> get loggedFoods => List.unmodifiable(_loggedFoods);
  List<Food> get likedFoods => List.unmodifiable(_likedFoods);

  void setUserId(String? userId) {
    if (_userId == userId) return;
    _userId = userId;
    _generation++;
    _offset = 0;
    loading = false;
    loadingMore = false;
    hasMore = false;
    error = null;
    _loggedFoods = [];
    _likedFoods = [];
    notifyListeners();
  }

  Future<void> load() async {
    final userId = _userId;
    if (userId == null) {
      error = 'Sign in to view your food history.';
      notifyListeners();
      return;
    }
    if (loading) return;
    final generation = ++_generation;
    loading = true;
    loadingMore = false;
    hasMore = false;
    error = null;
    _offset = 0;
    _loggedFoods = [];
    _likedFoods = [];
    notifyListeners();

    try {
      final results = await Future.wait<Object>([
        _meals.loadHistory(userId: userId, limit: pageSize),
        _foods.loadFavorites(),
      ]);
      if (!_isCurrent(userId, generation)) return;
      final entries = results[0] as List<MealEntry>;
      _loggedFoods = entries;
      _likedFoods = results[1] as List<Food>;
      _offset = entries.length;
      hasMore = entries.length == pageSize;
    } catch (loadError) {
      if (!_isCurrent(userId, generation)) return;
      debugPrint('Food history load failed: $loadError');
      error = 'Could not load your food history. Check your connection.';
    } finally {
      if (_isCurrent(userId, generation)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    final userId = _userId;
    if (userId == null || loading || loadingMore || !hasMore) return;
    final generation = _generation;
    loadingMore = true;
    error = null;
    notifyListeners();

    try {
      final entries = await _meals.loadHistory(
        userId: userId,
        offset: _offset,
        limit: pageSize,
      );
      if (!_isCurrent(userId, generation)) return;
      _loggedFoods = [..._loggedFoods, ...entries];
      _offset += entries.length;
      hasMore = entries.length == pageSize;
    } catch (loadError) {
      if (!_isCurrent(userId, generation)) return;
      debugPrint('Food history page load failed: $loadError');
      error = 'Could not load more logged foods. Check your connection.';
    } finally {
      if (_isCurrent(userId, generation)) {
        loadingMore = false;
        notifyListeners();
      }
    }
  }

  bool _isCurrent(String userId, int generation) =>
      _userId == userId && _generation == generation;
}
