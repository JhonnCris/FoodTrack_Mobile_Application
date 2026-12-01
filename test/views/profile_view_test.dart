import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/data/food_repository.dart';
import 'package:foodtrack/data/meal_repository.dart';
import 'package:foodtrack/data/pending_profile_store.dart';
import 'package:foodtrack/data/profile_repository.dart';
import 'package:foodtrack/models/food.dart';
import 'package:foodtrack/models/meal_entry.dart';
import 'package:foodtrack/models/user_profile.dart';
import 'package:foodtrack/viewmodels/food_history_viewmodel.dart';
import 'package:foodtrack/viewmodels/profile_viewmodel.dart';
import 'package:foodtrack/views/profile_view.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _ProfileRepositoryFake implements ProfileRepository {
  final saveCompleter = Completer<void>();

  @override
  Future<UserProfile?> load({String? userId}) async => UserProfile();

  @override
  Future<void> save(UserProfile profile, {required bool onboarded}) =>
      saveCompleter.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MealRepositoryFake implements MealRepository {
  @override
  Future<List<MealEntry>> loadHistory({
    required String userId,
    int offset = 0,
    int limit = 50,
  }) async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FoodRepositoryFake implements FoodRepository {
  @override
  Future<List<Food>> loadFavorites() async => [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('profile save banner keeps a non-empty action while saving', (
    tester,
  ) async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final repository = _ProfileRepositoryFake();
    final viewModel = ProfileViewModel(
      repository,
      client,
      PendingProfileStore.memory(),
      currentUserId: () => 'account-a',
      authStateChanges: const Stream.empty(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: viewModel,
        child: const MaterialApp(home: ProfileView()),
      ),
    );
    await tester.pumpAndSettle();
    expect(viewModel.loadState, ProfileLoadState.loaded);

    final save = viewModel.setCustomTargets(
      calories: 2000,
      protein: 100,
      carbs: 250,
      fat: 65,
    );
    await tester.pump(const Duration(milliseconds: 1));

    expect(viewModel.saving, isTrue);
    expect(find.text('Saving profile changes…'), findsOneWidget);
    expect(find.text('Saving…'), findsOneWidget);
    expect(tester.takeException(), isNull);

    repository.saveCompleter.complete();
    expect(await save, isTrue);
    await tester.pump();

    viewModel.dispose();
    client.dispose();
  });

  testWidgets('opens food history from the custom targets panel', (
    tester,
  ) async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    final viewModel = ProfileViewModel(
      _ProfileRepositoryFake(),
      client,
      PendingProfileStore.memory(),
      currentUserId: () => 'account-a',
      authStateChanges: const Stream.empty(),
    );
    final history = FoodHistoryViewModel(
      _MealRepositoryFake(),
      _FoodRepositoryFake(),
    )..setUserId('account-a');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: viewModel),
          ChangeNotifierProvider.value(value: history),
        ],
        child: const MaterialApp(home: ProfileView()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Set custom targets'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Food history'));
    await tester.tap(find.text('Food history'));
    await tester.pumpAndSettle();

    expect(find.text('Food history'), findsNWidgets(2));
    expect(find.text('Logged foods'), findsOneWidget);
    expect(find.text('Liked / favorites'), findsOneWidget);

    viewModel.dispose();
    history.dispose();
    client.dispose();
  });
}
