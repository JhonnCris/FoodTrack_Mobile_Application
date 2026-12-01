import 'package:flutter/foundation.dart';

import '../data/food_repository.dart';

class ReactionViewModel extends ChangeNotifier {
  ReactionViewModel(this._repository);

  final FoodRepository _repository;
  String? _userId;
  String? _foodId;
  int _requestId = 0;
  bool loading = false;
  bool reacted = false;
  int count = 0;
  String? error;

  void setUserId(String? userId) {
    if (_userId == userId) return;
    _userId = userId;
    _foodId = null;
    _requestId++;
    loading = false;
    reacted = false;
    count = 0;
    error = null;
    notifyListeners();
  }

  Future<void> loadFood(String foodId) async {
    if (_foodId == foodId && !loading) return;
    _foodId = foodId;
    final requestId = ++_requestId;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final state = await _repository.loadReactionState(foodId);
      if (_requestId != requestId) return;
      count = state.count;
      reacted = state.reacted;
    } catch (_) {
      if (_requestId != requestId) return;
      error = 'Could not load food reactions.';
    } finally {
      if (_requestId == requestId) {
        loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> toggle() async {
    final foodId = _foodId;
    if (foodId == null || loading || _userId == null) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      await _repository.toggleHelpful(foodId);
      final state = await _repository.loadReactionState(foodId);
      if (_foodId != foodId) return;
      count = state.count;
      reacted = state.reacted;
    } catch (_) {
      if (_foodId != foodId) return;
      error = 'Could not update your reaction.';
    } finally {
      if (_foodId == foodId) {
        loading = false;
        notifyListeners();
      }
    }
  }
}
