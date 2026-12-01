import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/data/food_repository.dart';
import 'package:foodtrack/data/meal_repository.dart';
import 'package:foodtrack/models/food.dart';
import 'package:foodtrack/models/meal_entry.dart';
import 'package:foodtrack/models/user_profile.dart';
import 'package:foodtrack/viewmodels/diary_viewmodel.dart';
import 'package:foodtrack/viewmodels/food_history_viewmodel.dart';
import 'package:foodtrack/viewmodels/profile_viewmodel.dart';
import 'package:foodtrack/views/food_history_sheet.dart';
import 'package:foodtrack/views/log_view.dart';
import 'package:provider/provider.dart';

class _MealRepositoryFake implements MealRepository {
  @override
  Future<List<MealEntry>> loadHistory({
    required String userId,
    int offset = 0,
    int limit = 50,
  }) async => [
    MealEntry(
      id: 'entry-1',
      food: _food('logged-food'),
      type: MealType.lunch,
      servings: 1,
      date: DateTime.utc(2026, 11, 20),
    ),
  ];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FoodRepositoryFake implements FoodRepository {
  @override
  Future<List<Food>> loadFavorites() async => [_food('liked-food')];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Food _food(String name) => Food(
  id: name,
  name: name,
  category: 'Test',
  emoji: '🍽️',
  servingLabel: '1 serving',
  calories: 100,
  protein: 10,
  carbs: 10,
  fat: 5,
);

class _LoadingDiary extends ChangeNotifier implements DiaryViewModel {
  @override
  String? get error => null;

  @override
  bool get loading => true;

  @override
  List<MealEntry> get entries => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Profile extends ChangeNotifier implements ProfileViewModel {
  @override
  final profile = UserProfile();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('history sheet switches between logs and liked foods', (
    tester,
  ) async {
    final history = FoodHistoryViewModel(
      _MealRepositoryFake(),
      _FoodRepositoryFake(),
    )..setUserId('account-a');
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      history.dispose();
    });

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: history,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => showFoodHistorySheet(context),
                  child: const Text('Open history'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open history'));
    await tester.pumpAndSettle();

    expect(find.text('Food history'), findsOneWidget);
    expect(find.text('logged-food'), findsOneWidget);
    await tester.tap(find.text('Liked / favorites'));
    await tester.pumpAndSettle();
    expect(find.text('liked-food'), findsOneWidget);

    await tester.tap(find.text('Logged foods'));
    await tester.pumpAndSettle();
    expect(find.text('logged-food'), findsOneWidget);
  });

  testWidgets('Daily Log switches to inline history and back to today', (
    tester,
  ) async {
    final history = FoodHistoryViewModel(
      _MealRepositoryFake(),
      _FoodRepositoryFake(),
    )..setUserId('account-a');
    final diary = _LoadingDiary();
    final profile = _Profile();
    addTearDown(history.dispose);
    addTearDown(diary.dispose);
    addTearDown(profile.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<FoodHistoryViewModel>.value(value: history),
          ChangeNotifierProvider<DiaryViewModel>.value(value: diary),
          ChangeNotifierProvider<ProfileViewModel>.value(value: profile),
        ],
        child: const MaterialApp(home: LogView()),
      ),
    );

    expect(find.text('Add food'), findsOneWidget);
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Daily log'), findsOneWidget);
    expect(find.text('logged-food'), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('Add food'), findsNothing);

    await tester.tap(find.text('Today'));
    await tester.pump();

    expect(find.text('logged-food'), findsNothing);
    expect(find.text('Add food'), findsOneWidget);
  });
}
