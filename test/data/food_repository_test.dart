import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/data/food_repository.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('Open Food Facts search maps only secure official product images', () async {
    Uri? requestedUri;
    final imageClient = MockClient((request) async {
      requestedUri = request.url;
      return http.Response(
        jsonEncode({
          'products': [
            {
              'code': 'product-with-front-image',
              'product_name': 'Oat drink',
              'nutriments': {'energy-kcal_100g': 45},
              'image_front_url':
                  'https://images.openfoodfacts.org/images/products/front.jpg',
            },
            {
              'code': 'product-with-fallback-image',
              'product_name': 'Soy drink',
              'nutriments': {'energy-kcal_100g': 40},
              'image_front_url':
                  'http://images.openfoodfacts.org/images/products/front.jpg',
              'image_url': 'https://images.openfoodfacts.org/images/products/product.jpg',
            },
            {
              'code': 'product-with-untrusted-image',
              'product_name': 'Rice drink',
              'nutriments': {'energy-kcal_100g': 50},
              'image_url': 'https://example.com/product.jpg',
            },
          ],
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final supabase = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
    );

    try {
      final foods = await FoodRepository(
        supabase,
        httpClient: imageClient,
      ).searchOpenFoodFacts('plant drink');

      expect(
        requestedUri!.queryParameters['fields'],
        contains('image_front_url'),
      );
      expect(foods, hasLength(3));
      expect(
        foods[0].sourceImageUrl,
        'https://images.openfoodfacts.org/images/products/front.jpg',
      );
      expect(
        foods[1].sourceImageUrl,
        'https://images.openfoodfacts.org/images/products/product.jpg',
      );
      expect(foods[2].sourceImageUrl, isNull);
    } finally {
      supabase.dispose();
      imageClient.close();
    }
  });

  test(
    'Wikimedia Commons image lookup keeps author and license attribution',
    () async {
      Uri? requestedUri;
      final imageClient = MockClient((request) async {
        requestedUri = request.url;
        return http.Response(
          jsonEncode({
            'query': {
              'pages': {
                '42': {
                  'imageinfo': [
                    {
                      'thumburl':
                          'https://thumb.wikimedia.org/food/biryani.jpg',
                      'descriptionurl':
                          'https://commons.wikimedia.org/wiki/File:Biryani.jpg',
                      'extmetadata': {
                        'Artist': {
                          'value': '<a href="/wiki/User:Chef">Chef</a>',
                        },
                        'LicenseShortName': {'value': 'CC BY-SA 4.0'},
                        'LicenseUrl': {
                          'value':
                              'https://creativecommons.org/licenses/by-sa/4.0',
                        },
                      },
                    },
                  ],
                },
              },
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final supabase = SupabaseClient(
        'https://example.supabase.co',
        'test-anon-key',
      );

      try {
        final image = await FoodRepository(
          supabase,
          httpClient: imageClient,
        ).searchWikimediaImage('Chicken biryani, cooked');

        expect(
          requestedUri!.queryParameters['gsrsearch'],
          'filetype:bitmap Chicken biryani',
        );
        expect(image?.url, 'https://thumb.wikimedia.org/food/biryani.jpg');
        expect(image?.attribution, contains('Photo by Chef'));
        expect(image?.attribution, contains('CC BY-SA 4.0'));
        expect(
          image?.attribution,
          contains('https://commons.wikimedia.org/wiki/File:Biryani.jpg'),
        );
        expect(
          image?.attribution,
          contains('https://creativecommons.org/licenses/by-sa/4.0'),
        );
      } finally {
        supabase.dispose();
        imageClient.close();
      }
    },
  );
}
