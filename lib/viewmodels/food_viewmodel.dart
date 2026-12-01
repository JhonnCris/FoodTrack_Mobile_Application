import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/food_repository.dart';
import '../models/food.dart';

class FoodViewModel extends ChangeNotifier {
  FoodViewModel(this._repo);

  static const _pageSize = 50;

  final FoodRepository _repo;
  String _query = '', _category = 'All';
  List<Food> _foods = [];
  List<String> _categories = ['All'];
  String? _userId;
  int _loadGeneration = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  bool _categoriesLoaded = false;
  List<Food> _onlineResults = [];
  bool _onlineLoading = false;
  String? _onlineError;
  String? _onlineSource;
  int _onlineGeneration = 0;
  String? _error;
  Timer? _searchTimer;

  String get query => _query;
  String get category => _category;
  List<Food> get foods => List.unmodifiable(_foods);
  List<Food> get results => List.unmodifiable(_foods);
  List<Food> get onlineResults => List.unmodifiable(_onlineResults);
  bool get onlineLoading => _onlineLoading;
  String? get onlineError => _onlineError;
  String? get onlineSource => _onlineSource;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get hasMore => _hasMore;
  String? get error => _error;
  List<String> get categories => List.unmodifiable(_categories);

  void setUserId(String? userId) {
    if (_userId == userId) return;
    _userId = userId;
    _searchTimer?.cancel();
    _onlineGeneration++;
    _onlineResults = [];
    _onlineSource = null;
    _onlineError = null;
    _onlineLoading = false;
    _loadGeneration++;
    _foods = [];
    _categories = ['All'];
    _categoriesLoaded = false;
    _error = null;
    _hasMore = false;
    _loadingMore = false;
    _loading = userId != null;
    notifyListeners();
    if (userId != null) {
      unawaited(load());
    }
  }

  Future<void> load() async {
    final userId = _userId;
    if (userId == null) return;
    final generation = ++_loadGeneration;
    _searchTimer?.cancel();
    _foods = [];
    _hasMore = false;
    _loading = true;
    _loadingMore = false;
    _error = null;
    notifyListeners();

    try {
      final pageFuture = _repo.loadFoods(
        search: _query,
        category: _category == 'All' ? null : _category,
        limit: _pageSize,
      );
      final categoriesFuture = _categoriesLoaded
          ? Future<List<String>>.value(_categories.skip(1).toList())
          : _repo.loadCategories();
      final results = await Future.wait<Object>([pageFuture, categoriesFuture]);
      if (_userId != userId || _loadGeneration != generation) return;
      final page = results[0] as List<Food>;
      final categories = results[1] as List<String>;
      _foods = page;
      _hasMore = page.length == _pageSize;
      _categories = ['All', ...categories];
      _categoriesLoaded = true;
    } catch (_) {
      if (_userId != userId || _loadGeneration != generation) return;
      _error = 'Unable to load foods.';
    } finally {
      if (_userId == userId && _loadGeneration == generation) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    final userId = _userId;
    if (userId == null || _loading || _loadingMore || !_hasMore) return;
    final generation = _loadGeneration;
    final offset = _foods.length;
    _loadingMore = true;
    _error = null;
    notifyListeners();
    try {
      final page = await _repo.loadFoods(
        search: _query,
        category: _category == 'All' ? null : _category,
        offset: offset,
        limit: _pageSize,
      );
      if (_userId != userId || _loadGeneration != generation) return;
      _foods = [..._foods, ...page];
      _hasMore = page.length == _pageSize;
    } catch (_) {
      if (_userId != userId || _loadGeneration != generation) return;
      _error = 'Unable to load more foods.';
    } finally {
      if (_userId == userId && _loadGeneration == generation) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  void setQuery(String query, {bool keepOnlineSource = false}) {
    if (_query == query) return;
    _query = query;
    _onlineGeneration++;
    _onlineResults = [];
    _onlineError = null;
    if (!keepOnlineSource) _onlineSource = null;
    _onlineLoading = false;
    _searchTimer?.cancel();
    _loadGeneration++;
    _foods = [];
    _hasMore = false;
    _loadingMore = false;
    _loading = _userId != null;
    _error = null;
    notifyListeners();
    _searchTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(load());
    });
  }

  void showCatalog() {
    if (_onlineSource == null && _onlineError == null) return;
    _onlineGeneration++;
    _onlineSource = null;
    _onlineResults = [];
    _onlineError = null;
    _onlineLoading = false;
    notifyListeners();
  }

  Future<void> searchOnline(String source, {String? query}) async {
    if (_userId == null) {
      _onlineError = 'Sign in to search online food sources.';
      notifyListeners();
      return;
    }
    if (source != 'openfoodfacts' && source != 'usda') {
      throw ArgumentError.value(source, 'source');
    }
    final searchTerm = query?.trim() ?? _query;
    _onlineLoading = true;
    _onlineError = null;
    _onlineResults = [];
    _onlineSource = source;
    final requestId = ++_onlineGeneration;
    notifyListeners();
    try {
      final results = source == 'openfoodfacts'
          ? await _repo.searchOpenFoodFacts(searchTerm)
          : await _repo.searchUsda(searchTerm);
      if (_onlineGeneration != requestId) return;
      _onlineResults = results;
    } catch (_) {
      if (_onlineGeneration != requestId) return;
      _onlineError = source == 'openfoodfacts'
          ? 'Open Food Facts search failed. Check your connection and try again.'
          : 'USDA search failed. Check the Edge Function and try again.';
    } finally {
      if (_onlineGeneration == requestId) {
        _onlineLoading = false;
        notifyListeners();
      }
    }
  }

  Future<Food> saveExternalFood(Food food) async {
    final userId = _userId;
    if (userId == null) throw StateError('You must be signed in to save food.');
    final saved = await _repo.saveExternalFood(food);
    if (_userId == userId) unawaited(load());
    return saved;
  }

  Future<List<Food>> findSimilarFoods(String name) =>
      _repo.findSimilarFoods(name);

  Future<void> reportFood(String foodId, String reason) =>
      _repo.reportFood(foodId, reason);

  void setCategory(String category) {
    if (_category == category) return;
    _category = category;
    unawaited(load());
  }

  Future<Food> addCustom({
    required String name,
    required String category,
    required String servingLabel,
    required String description,
    required double calories,
    required double? protein,
    required double? carbs,
    required double? fat,
    double? fiber = 0,
    double? sugar = 0,
    double? sodium = 0,
    Uint8List? imageBytes,
    String imageContentType = 'image/jpeg',
    Food? nutritionSource,
  }) async {
    final userId = _userId;
    if (userId == null) {
      throw StateError('You must be signed in to create a food.');
    }
    final food = await _repo.addCustom(
      name: name,
      category: category,
      servingLabel: servingLabel,
      description: description,
      calories: calories,
      protein: protein,
      carbs: carbs,
      fat: fat,
      fiber: fiber,
      sugar: sugar,
      sodium: sodium,
      imageBytes: imageBytes,
      imageContentType: imageContentType,
      nutritionSource: nutritionSource,
    );
    if (_userId == userId &&
        (_category == 'All' || _category == food.category) &&
        (_query.isEmpty ||
            food.name.toLowerCase().contains(_query.toLowerCase()))) {
      unawaited(load());
    }
    return food;
  }

  Future<Food> addFoodPhoto({
    required Food food,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final updated = await _repo.addFoodPhoto(
      food: food,
      bytes: bytes,
      contentType: contentType,
    );
    unawaited(load());
    return updated;
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }
}
