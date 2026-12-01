// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:foodtrack/core/app_services.dart';
import 'package:foodtrack/main.dart';

void main() {
  testWidgets('shows setup instructions when services are unavailable', (
    WidgetTester tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(const FoodTrackApp());
    final theme = Theme.of(tester.element(find.text('Configuration required')));
    expect(theme.scaffoldBackgroundColor, Colors.white);
    expect(theme.colorScheme.primary, const Color(0xFF2E7D5B));

    expect(find.text('Configuration required'), findsOneWidget);
    expect(
      find.textContaining('flutter run --dart-define-from-file'),
      findsOneWidget,
    );
  });

  testWidgets(
    'starts with injected Supabase services without global initialization',
    (WidgetTester tester) async {
      final client = SupabaseClient(
        'https://example.supabase.co',
        'test-anon-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );

      await tester.pumpWidget(FoodTrackApp(services: AppServices(client)));
      await tester.pump();

      expect(find.text('Welcome back'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Image &&
              widget.image is AssetImage &&
              (widget.image as AssetImage).assetName ==
                  'assets/images/branding/foodtrack_logo.webp',
        ),
        findsOneWidget,
      );
    },
  );
}
