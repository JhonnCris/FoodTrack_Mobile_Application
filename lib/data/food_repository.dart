import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/food.dart';

class FoodRepository {
  FoodRepository(this._client, {this.httpClient});

  final SupabaseClient _client;
  final http.Client? httpClient;
  static const _openFoodFactsBase = 'https://world.openfoodfacts.org';
  final Map<String, Future<FoodSourceImage?>> _commonsImageCache = {};

  String? get currentUserId => _client.auth.currentUser?.id;

  String publicImageUrl(String imagePath) =>
      _client.storage.from('food-images').getPublicUrl(imagePath);

  static const _foodSelect =
      '*, food_categories(display_name), '
      'food_allergens(allergens(code)), food_diet_tags(diet_tag_code)';
  static const _foodSelectWithCategoryFilter =
      '*, food_categories!inner(display_name), '
      'food_allergens(allergens(code)), food_diet_tags(diet_tag_code)';

  Future<List<Food>> loadFoods({
    String? search,
    String? category,
    int offset = 0,
    int limit = 50,
  }) async {
    if (offset < 0 || limit < 1 || limit > 500) {
      throw ArgumentError('Food page must use offset >= 0 and limit 1..500.');
    }

    final selectedFields = category == null
        ? _foodSelect
        : _foodSelectWithCategoryFilter;
    final normalizedSearch = search?.trim();
    final rankedRows = await _client.rpc(
      'search_food_ids',
      params: {
        'p_search': normalizedSearch == null || normalizedSearch.isEmpty
            ? null
            : normalizedSearch,
        'p_category': category,
        'p_offset': offset,
        'p_limit': limit,
      },
    );
    final scores = (rankedRows as List)
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
    if (scores.isEmpty) return [];
    final ids = scores.map((row) => row['food_id'] as String).toList();
    final rows = await _client
        .from('foods')
        .select(selectedFields)
        .inFilter('id', ids);
    final foodsById = {
      for (final row in rows as List)
        (row['id'] as String): _food(Map<String, dynamic>.from(row)),
    };
    return scores
        .map((score) {
          final food = foodsById[score['food_id']];
          return food?.copyWith(
            reactionCount: (score['reaction_count'] as num).toInt(),
          );
        })
        .whereType<Food>()
        .toList();
  }

  Future<List<Food>> loadAllFoods() async {
    const pageSize = 500;
    final foods = <Food>[];
    var offset = 0;
    while (true) {
      final page = await loadFoods(offset: offset, limit: pageSize);
      foods.addAll(page);
      if (page.length < pageSize) return foods;
      offset += page.length;
    }
  }

  Future<List<String>> loadCategories() async {
    final rows = await _client
        .from('food_categories')
        .select('display_name')
        .order('display_name');
    return (rows as List)
        .map((row) => (row as Map)['display_name'] as String)
        .toList();
  }

  Future<List<Food>> loadFavorites() async {
    final rows = await _client
        .from('user_favorites')
        .select(
          'foods(*, food_categories(display_name), food_allergens(allergens(code)), food_diet_tags(diet_tag_code))',
        )
        .order('created_at', ascending: false);
    return (rows as List)
        .map((row) => _food(Map<String, dynamic>.from(row['foods'] as Map)))
        .toList();
  }

  Future<List<Food>> searchOpenFoodFacts(String search) async {
    final query = search.trim();
    if (query.length < 2) return [];
    final isBarcode = RegExp(r'^\d{8,14}$').hasMatch(query);
    final uri = isBarcode
        ? Uri.parse('$_openFoodFactsBase/api/v2/product/$query.json').replace(
            queryParameters: {
              'fields':
                  'code,product_name,brands,quantity,nutriments,'
                  'image_front_url,image_url',
            },
          )
        : Uri.https('world.openfoodfacts.org', '/cgi/search.pl', {
            'search_terms': query,
            'search_simple': '1',
            'action': 'process',
            'json': '1',
            'page_size': '20',
            'fields':
                'code,product_name,brands,quantity,nutriments,'
                'image_front_url,image_url',
          });
    final headers = {'User-Agent': 'FoodTrack/1.0 (mobile food search)'};
    final client = httpClient;
    final response =
        await (client == null
                ? http.get(uri, headers: headers)
                : client.get(uri, headers: headers))
            .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('Open Food Facts returned ${response.statusCode}.');
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final products = isBarcode
        ? (data['status'] == 1 && data['product'] is Map
              ? [data['product']]
              : const [])
        : data['products'] as List? ?? const [];
    return products
        .whereType<Map>()
        .map(
          (product) => _openFoodFactsFood(Map<String, dynamic>.from(product)),
        )
        .whereType<Food>()
        .toList();
  }

  Future<List<Food>> searchUsda(String search) async {
    final query = search.trim();
    if (query.length < 2) return [];
    final response = await _client.functions.invoke(
      'usda-food-search',
      body: {'query': query},
    );
    final data = response.data;
    if (data is! Map) {
      throw const FormatException('USDA search returned an invalid response.');
    }
    final results = data['foods'];
    if (results is! List) {
      throw const FormatException('USDA search response has no food results.');
    }
    return results
        .whereType<Map>()
        .map((row) => _usdaFood(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<FoodSourceImage?> searchWikimediaImage(String search) {
    final query = search.trim().split(RegExp(r'[,()]')).first.trim();
    if (query.length < 2) return Future.value(null);
    final cacheKey = query.toLowerCase();
    return _commonsImageCache.putIfAbsent(
      cacheKey,
      () => _fetchWikimediaImageAndCache(query, cacheKey),
    );
  }

  Future<FoodSourceImage?> _fetchWikimediaImageAndCache(
    String query,
    String cacheKey,
  ) async {
    try {
      return await _fetchWikimediaImage(query);
    } on Exception {
      _commonsImageCache.remove(cacheKey);
      rethrow;
    }
  }

  Future<Food> saveExternalFood(Food food) async {
    if ((food.source != 'openfoodfacts' && food.source != 'usda') ||
        food.externalId == null ||
        food.externalId!.isEmpty) {
      throw ArgumentError('An external food source and ID are required.');
    }
    if (!food.isNutrientAvailable('calories')) {
      throw ArgumentError(
        'This food has no calorie value and cannot be saved.',
      );
    }

    final existing = await _client
        .from('foods')
        .select(_foodSelect)
        .eq('source', food.source)
        .eq('external_id', food.externalId!)
        .maybeSingle();
    if (existing != null) {
      return _food(Map<String, dynamic>.from(existing));
    }

    final category = await _client
        .from('food_categories')
        .select('id')
        .eq('code', 'custom')
        .single();
    final sourceName = food.source == 'openfoodfacts'
        ? 'Open Food Facts'
        : 'USDA FoodData Central';
    try {
      final row = await _client
          .from('foods')
          .insert({
            'name': food.name,
            'serving_label': food.servingLabel,
            'calories_kcal': food.calories,
            'protein_g': food.isNutrientAvailable('protein')
                ? food.protein
                : null,
            'carbs_g': food.isNutrientAvailable('carbs') ? food.carbs : null,
            'fat_g': food.isNutrientAvailable('fat') ? food.fat : null,
            'fiber_g': food.isNutrientAvailable('fiber') ? food.fiber : null,
            'sugar_g': food.isNutrientAvailable('sugar') ? food.sugar : null,
            'sodium_mg': food.isNutrientAvailable('sodium')
                ? food.sodium
                : null,
            'description': food.description,
            'category_id': category['id'],
            'source': food.source,
            'external_id': food.externalId,
            'source_image_url': food.sourceImageUrl,
            'source_name': sourceName,
            'nutrition_source_name': sourceName,
            'nutrition_source_url': _sourceUrl(food),
            'created_by': null,
            'created_by_user_id': null,
            'visibility': 'public',
            'is_hidden': false,
            'is_verified': false,
          })
          .select(_foodSelect)
          .single();
      return _food(Map<String, dynamic>.from(row));
    } on PostgrestException catch (error) {
      if (error.code != '23505') rethrow;
      final duplicate = await _client
          .from('foods')
          .select(_foodSelect)
          .eq('source', food.source)
          .eq('external_id', food.externalId!)
          .single();
      return _food(Map<String, dynamic>.from(duplicate));
    }
  }

  Future<List<Food>> findSimilarFoods(String name) async {
    final query = name.trim();
    if (query.length < 2) return [];
    final rows = await _client
        .from('foods')
        .select(_foodSelect)
        .textSearch(
          'name',
          query,
          config: 'simple',
          type: TextSearchType.websearch,
        )
        .limit(5);
    return (rows as List)
        .map((row) => _food(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> reportFood(String foodId, String reason) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('You must be signed in to report food.');
    }
    await _client.from('food_reports').insert({
      'user_id': userId,
      'food_id': foodId,
      'reason': reason.trim(),
    });
  }

  Future<({int count, bool reacted})> loadReactionState(String foodId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('You must be signed in to react.');
    final count = await _client
        .from('food_reaction_counts')
        .select('reaction_count')
        .eq('food_id', foodId)
        .maybeSingle();
    final reaction = await _client
        .from('food_reactions')
        .select('reaction')
        .eq('user_id', userId)
        .eq('food_id', foodId)
        .maybeSingle();
    return (
      count: (count?['reaction_count'] as num?)?.toInt() ?? 0,
      reacted: reaction != null,
    );
  }

  Future<void> toggleHelpful(String foodId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('You must be signed in to react.');
    final existing = await _client
        .from('food_reactions')
        .select('user_id')
        .eq('user_id', userId)
        .eq('food_id', foodId)
        .maybeSingle();
    if (existing == null) {
      await _client.from('food_reactions').insert({
        'user_id': userId,
        'food_id': foodId,
        'reaction': 'helpful',
      });
    } else {
      await _client
          .from('food_reactions')
          .delete()
          .eq('user_id', userId)
          .eq('food_id', foodId);
    }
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
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('You must be signed in to create a food.');
    }
    if (nutritionSource != null &&
        nutritionSource.source != 'openfoodfacts' &&
        nutritionSource.source != 'usda') {
      throw ArgumentError('Nutrition source must be Open Food Facts or USDA.');
    }
    final requestedCategory = category.trim();
    final categoryRow = requestedCategory.isEmpty
        ? null
        : await _client
              .from('food_categories')
              .select('id')
              .ilike('display_name', requestedCategory)
              .maybeSingle();
    final fallbackCategory = await _client
        .from('food_categories')
        .select('id')
        .eq('code', 'custom')
        .single();
    final sourceName = nutritionSource == null
        ? null
        : nutritionSource.source == 'openfoodfacts'
        ? 'Open Food Facts'
        : 'USDA FoodData Central';
    final row = await _client
        .from('foods')
        .insert({
          'name': name,
          'serving_label': servingLabel.isEmpty ? '1 serving' : servingLabel,
          'calories_kcal': calories,
          'protein_g': protein,
          'carbs_g': carbs,
          'fat_g': fat,
          'fiber_g': fiber,
          'sugar_g': sugar,
          'sodium_mg': sodium,
          'description': description,
          'category_id': categoryRow?['id'] ?? fallbackCategory['id'],
          'created_by': userId,
          'created_by_user_id': userId,
          'visibility': 'public',
          'is_hidden': false,
          'source': 'user',
          'emoji': '🍽️',
          'is_verified': false,
          'source_name': sourceName,
          'nutrition_source_name': sourceName,
          'nutrition_source_url': nutritionSource == null
              ? null
              : _sourceUrl(nutritionSource),
        })
        .select(_foodSelect)
        .single();
    var imagePath = row['image_path'] as String?;
    if (imageBytes != null) {
      try {
        imagePath = await _uploadFoodImage(
          userId: userId,
          foodId: row['id'] as String,
          bytes: imageBytes,
          contentType: imageContentType,
        );
        await _client
            .from('foods')
            .update({'image_path': imagePath})
            .eq('id', row['id'] as String)
            .eq('created_by', userId)
            .select('id')
            .single();
      } catch (error) {
        try {
          if (imagePath != null) {
            await _client.storage.from('food-images').remove([imagePath]);
          }
          await _client
              .from('foods')
              .delete()
              .eq('id', row['id'] as String)
              .eq('created_by', userId);
        } catch (cleanupError) {
          throw StateError(
            'Food save failed ($error) and cleanup failed ($cleanupError).',
          );
        }
        rethrow;
      }
    }
    return _food({...Map<String, dynamic>.from(row), 'image_path': imagePath});
  }

  Future<Food> addFoodPhoto({
    required Food food,
    required Uint8List bytes,
    required String contentType,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || food.createdBy != userId) {
      throw StateError('Only the food creator can add its photo.');
    }
    if (food.source != 'user') {
      throw StateError('Photos can only be added to user-posted foods.');
    }
    if (food.imagePath != null) {
      throw StateError('This food already has a photo.');
    }
    final path = await _uploadFoodImage(
      userId: userId,
      foodId: food.id,
      bytes: bytes,
      contentType: contentType,
    );
    try {
      await _client
          .from('foods')
          .update({'image_path': path})
          .eq('id', food.id)
          .eq('created_by', userId)
          .select('id')
          .single();
    } catch (error) {
      await _client.storage.from('food-images').remove([path]);
      rethrow;
    }
    return food.copyWith(imagePath: path);
  }

  Future<String> _uploadFoodImage({
    required String userId,
    required String foodId,
    required Uint8List bytes,
    required String contentType,
  }) async {
    const maxImageBytes = 5 * 1024 * 1024;
    if (bytes.isEmpty || bytes.length > maxImageBytes) {
      throw ArgumentError('Food images must be smaller than 5 MB.');
    }
    const extensions = {
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
    };
    final extension = extensions[contentType];
    if (extension == null) {
      throw ArgumentError('Only JPEG, PNG, and WebP images are supported.');
    }
    final path =
        '$userId/$foodId/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await _client.storage
        .from('food-images')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType),
        );
    return path;
  }

  Food _food(Map<String, dynamic> row) {
    return Food.fromJson(row);
  }

  Food? _openFoodFactsFood(Map<String, dynamic> row) {
    final id = row['code']?.toString();
    final name = (row['product_name'] as String?)?.trim();
    if (id == null || id.isEmpty || name == null || name.isEmpty) return null;
    final nutrients = row['nutriments'] as Map? ?? const {};
    double? nutrient(String key) => (nutrients[key] as num?)?.toDouble();
    final calorieValue =
        nutrient('energy-kcal_100g') ?? nutrient('energy_100g');
    final calories = calorieValue == null
        ? 0.0
        : nutrient('energy-kcal_100g') ?? calorieValue.toDouble() / 4.184;
    final brand = (row['brands'] as String?)?.trim();
    final values = <String, double?>{
      'protein': nutrient('proteins_100g'),
      'carbs': nutrient('carbohydrates_100g'),
      'fat': nutrient('fat_100g'),
      'fiber': nutrient('fiber_100g'),
      'sugar': nutrient('sugars_100g'),
      'sodium': nutrient('sodium_100g') == null
          ? null
          : nutrient('sodium_100g')! * 1000,
    };
    final imageUrl = _openFoodFactsImageUrl(row);
    return Food(
      id: 'external:openfoodfacts:$id',
      name: brand == null || brand.isEmpty ? name : '$name ($brand)',
      category: 'Custom',
      emoji: '🍽️',
      servingLabel: '100 g',
      calories: calories,
      protein: values['protein'] ?? 0,
      carbs: values['carbs'] ?? 0,
      fat: values['fat'] ?? 0,
      fiber: values['fiber'] ?? 0,
      sugar: values['sugar'] ?? 0,
      sodium: values['sodium'] ?? 0,
      description: 'Nutrition values per 100 g from Open Food Facts.',
      source: 'openfoodfacts',
      externalId: id,
      sourceImageUrl: imageUrl,
      unavailableNutrients: {
        if (calorieValue == null) 'calories',
        if (values['protein'] == null) 'protein',
        if (values['carbs'] == null) 'carbs',
        if (values['fat'] == null) 'fat',
        if (values['fiber'] == null) 'fiber',
        if (values['sugar'] == null) 'sugar',
        if (values['sodium'] == null) 'sodium',
      },
    );
  }

  String? _openFoodFactsImageUrl(Map<String, dynamic> row) {
    for (final value in [row['image_front_url'], row['image_url']]) {
      if (value is! String) continue;
      final uri = Uri.tryParse(value);
      if (uri != null &&
          uri.scheme == 'https' &&
          uri.host == 'images.openfoodfacts.org') {
        return uri.toString();
      }
    }
    return null;
  }

  Future<FoodSourceImage?> _fetchWikimediaImage(String query) async {
    final uri = Uri.https('commons.wikimedia.org', '/w/api.php', {
      'action': 'query',
      'format': 'json',
      'generator': 'search',
      'gsrnamespace': '6',
      'gsrlimit': '8',
      'gsrsearch': 'filetype:bitmap $query',
      'prop': 'imageinfo',
      'iiprop': 'url|extmetadata',
      'iiurlwidth': '480',
    });
    final headers = {
      'User-Agent': 'FoodTrack/1.0 (https://github.com/JhonnCris/FoodTrack_Mobile_Application)',
    };
    final client = httpClient;
    final response =
        await (client == null
                ? http.get(uri, headers: headers)
                : client.get(uri, headers: headers))
            .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw Exception('Wikimedia Commons returned ${response.statusCode}.');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final pages = (data['query'] as Map?)?['pages'];
    if (pages is! Map) return null;
    for (final page in pages.values.whereType<Map>()) {
      final imageInfoRows = page['imageinfo'] as List?;
      if (imageInfoRows == null || imageInfoRows.isEmpty) continue;
      final imageInfo = imageInfoRows.first;
      if (imageInfo is! Map) continue;
      final imageUrl = _wikimediaImageUrl(
        imageInfo['thumburl'] as String? ?? imageInfo['url'] as String?,
      );
      final pageUrl = _wikimediaPageUrl(imageInfo['descriptionurl'] as String?);
      final metadata = imageInfo['extmetadata'] as Map?;
      final artist = _commonsMetadataText(metadata, 'Artist');
      final license = _commonsMetadataText(metadata, 'LicenseShortName');
      final licenseUrl = _httpsMetadataUrl(
        _commonsMetadataText(metadata, 'LicenseUrl'),
      );
      if (imageUrl == null || pageUrl == null || license == null) continue;

      final credit = [
        if (artist != null) 'Photo by $artist.',
        '$license.',
        'Wikimedia Commons: $pageUrl',
        if (licenseUrl != null) 'License details: $licenseUrl',
      ].join(' ');
      return FoodSourceImage(url: imageUrl, attribution: credit);
    }
    return null;
  }

  String? _commonsMetadataText(Map? metadata, String key) {
    final value = (metadata?[key] as Map?)?['value'];
    if (value is! String) return null;
    final text = value
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&nbsp;', ' ')
        .trim();
    return text.isEmpty ? null : text;
  }

  String? _wikimediaImageUrl(String? value) {
    final uri = value == null ? null : Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        (uri.host != 'thumb.wikimedia.org' &&
            uri.host != 'upload.wikimedia.org')) {
      return null;
    }
    return uri.toString();
  }

  String? _wikimediaPageUrl(String? value) {
    final uri = value == null ? null : Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host != 'commons.wikimedia.org') {
      return null;
    }
    return uri.toString();
  }

  String? _httpsMetadataUrl(String? value) {
    final uri = value == null ? null : Uri.tryParse(value);
    if (uri == null || uri.scheme != 'https') return null;
    return uri.toString();
  }

  Food _usdaFood(Map<String, dynamic> row) {
    final id = row['fdcId']?.toString();
    if (id == null || id.isEmpty) {
      throw const FormatException('A USDA result has no FDC ID.');
    }
    final nutrients = row['foodNutrients'] as List? ?? const [];
    double? nutrient(int nutrientId) {
      for (final item in nutrients.whereType<Map>()) {
        if (item['nutrientId'] == nutrientId ||
            (item['nutrient'] as Map?)?['id'] == nutrientId) {
          return (item['value'] as num?)?.toDouble() ??
              (item['amount'] as num?)?.toDouble();
        }
      }
      return null;
    }

    final calories = nutrient(1008) ?? nutrient(2048) ?? nutrient(2047);
    final servingSize = (row['servingSize'] as num?)?.toDouble();
    final servingUnit = (row['servingSizeUnit'] as String?)?.trim();
    final isBranded = row['dataType'] == 'Branded';
    final gramServing = const {
      'g',
      'gram',
      'grams',
    }.contains(servingUnit?.toLowerCase());
    final scale =
        isBranded && gramServing && servingSize != null && servingSize > 0
        ? 100 / servingSize
        : 1.0;
    final servingLabel = isBranded && !gramServing
        ? '${servingSize ?? 1} ${servingUnit ?? 'serving'}'
        : '100 g';
    final values = <String, double?>{
      'protein': nutrient(1003) == null ? null : nutrient(1003)! * scale,
      'fat': nutrient(1004) == null ? null : nutrient(1004)! * scale,
      'carbs': nutrient(1005) == null ? null : nutrient(1005)! * scale,
      'fiber': nutrient(1079) == null ? null : nutrient(1079)! * scale,
      'sugar': nutrient(2000) == null ? null : nutrient(2000)! * scale,
      'sodium': nutrient(1093) == null ? null : nutrient(1093)! * scale,
    };
    final description = (row['description'] as String?)?.trim();
    if (description == null || description.isEmpty) {
      throw const FormatException('A USDA result has no food name.');
    }
    return Food(
      id: 'external:usda:$id',
      name: description,
      category: 'Custom',
      emoji: '🍽️',
      servingLabel: servingLabel,
      calories: calories == null ? 0 : calories * scale,
      protein: values['protein'] ?? 0,
      carbs: values['carbs'] ?? 0,
      fat: values['fat'] ?? 0,
      fiber: values['fiber'] ?? 0,
      sugar: values['sugar'] ?? 0,
      sodium: values['sodium'] ?? 0,
      description: 'Nutrition values per 100 g from USDA FoodData Central.',
      source: 'usda',
      externalId: id,
      unavailableNutrients: {
        if (calories == null) 'calories',
        if (values['protein'] == null) 'protein',
        if (values['carbs'] == null) 'carbs',
        if (values['fat'] == null) 'fat',
        if (values['fiber'] == null) 'fiber',
        if (values['sugar'] == null) 'sugar',
        if (values['sodium'] == null) 'sodium',
      },
    );
  }

  String _sourceUrl(Food food) => food.source == 'openfoodfacts'
      ? 'https://world.openfoodfacts.org/product/${food.externalId}'
      : 'https://fdc.nal.usda.gov/food-details/${food.externalId}/nutrients';
}
