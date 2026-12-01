import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/data/meal_repository.dart';
import 'package:foodtrack/models/meal_entry.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('loads a user-scoped history page newest first', () async {
    final httpClient = MockClient((request) async {
      expect(request.url.path, endsWith('/meal_entries'));
      expect(request.url.queryParameters['user_id'], 'eq.account-a');
      expect(
        request.url.queryParameters['order'],
        startsWith('logged_at.desc'),
      );
      return _jsonResponse([
        {
          'id': 'entry-old',
          'meal_type_code': 'dinner',
          'servings': 2,
          'logged_at': '2026-11-18T18:00:00Z',
          'foods': {
            'id': 'food-a',
            'name': 'Black Beans',
            'serving_label': '1 cup',
            'calories_kcal': 227,
            'protein_g': 15,
            'carbs_g': 41,
            'fat_g': 1,
            'food_categories': {'display_name': 'Legumes'},
            'food_allergens': [],
            'food_diet_tags': [],
          },
          'meal_entry_nutrition': {
            'calories_kcal': 454,
            'protein_g': 30,
            'carbs_g': 82,
            'fat_g': 2,
          },
        },
      ], request);
    });
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: httpClient,
    );

    try {
      final entries = await MealRepository(client)
          .loadHistory(userId: 'account-a');

      expect(entries, hasLength(1));
      expect(entries.single.type, MealType.dinner);
      expect(entries.single.servings, 2);
      expect(entries.single.calories, 454);
    } finally {
      client.dispose();
      httpClient.close();
    }
  });

  test('loads nutrition snapshots returned as objects or lists', () async {
    final snapshot = {
      'calories_kcal': 234.5,
      'protein_g': 18.0,
      'carbs_g': 24.0,
      'fat_g': 7.5,
    };

    for (final nutrition in [
      snapshot,
      [snapshot],
    ]) {
      final httpClient = MockClient((request) async {
        if (request.url.path.endsWith('/rpc/current_day_bounds')) {
          return _jsonResponse({
            'start_at': '2026-11-13T00:00:00+08:00',
            'end_at': '2026-11-14T00:00:00+08:00',
          }, request);
        }
        if (request.url.path.endsWith('/meal_entries')) {
          return _jsonResponse([
            {
              'id': 'entry-a',
              'meal_type_code': 'lunch',
              'servings': 1,
              'logged_at': '2026-11-13T04:00:00Z',
              'foods': {
                'id': 'food-a',
                'name': 'Black Beans',
                'serving_label': '1 cup',
                'calories_kcal': 227,
                'protein_g': 15,
                'carbs_g': 41,
                'fat_g': 1,
                'fiber_g': 15,
                'sugar_g': 1,
                'sodium_mg': 2,
                'source': 'openfoodfacts',
                'external_id': 'barcode-a',
                'source_image_url': 'https://images.openfoodfacts.org/images/products/front.jpg',
                'food_categories': {'display_name': 'Legumes'},
                'food_allergens': [],
                'food_diet_tags': [],
              },
              'meal_entry_nutrition': nutrition,
            },
          ], request);
        }
        return _jsonResponse({'message': 'Unexpected request'}, request, 404);
      });
      final client = SupabaseClient(
        'https://example.supabase.co',
        'test-anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: httpClient,
      );

      try {
        final entries = await MealRepository(client).loadToday('Asia/Manila');

        expect(entries, hasLength(1));
        expect(entries.single.calories, 234.5);
        expect(entries.single.protein, 18);
        expect(entries.single.food.source, 'openfoodfacts');
        expect(
          entries.single.food.sourceImageUrl,
          'https://images.openfoodfacts.org/images/products/front.jpg',
        );
      } finally {
        client.dispose();
        httpClient.close();
      }
    }
  });
}

Response _jsonResponse(Object body, Request request, [int statusCode = 200]) =>
    Response(
      jsonEncode(body),
      statusCode,
      headers: {'content-type': 'application/json'},
      request: request,
    );
