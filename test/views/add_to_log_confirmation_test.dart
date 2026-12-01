import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/models/food.dart';
import 'package:foodtrack/models/meal_entry.dart';
import 'package:foodtrack/models/user_profile.dart';
import 'package:foodtrack/viewmodels/diary_viewmodel.dart';
import 'package:foodtrack/viewmodels/profile_viewmodel.dart';
import 'package:foodtrack/views/widgets/common_widgets.dart';
import 'package:provider/provider.dart';

class _DiaryFake extends ChangeNotifier implements DiaryViewModel {
  @override
  double totalCalories = 1900;
  @override
  double totalProtein = 80;
  @override
  double totalCarbs = 200;
  @override
  double totalFat = 50;
  @override
  String? error;
  int addCalls = 0;

  @override
  bool get hasIncompleteNutrition => false;

  @override
  Future<bool> add(Food food, MealType type, double servings) async {
    addCalls++;
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _ProfileFake extends ChangeNotifier implements ProfileViewModel {
  @override
  final profile = UserProfile()
    ..calorieTarget = 2000
    ..proteinTarget = 100
    ..carbsTarget = 250
    ..fatTarget = 65;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Food _food({double calories = 200}) => Food(
  id: 'test-food',
  name: 'Test food',
  category: 'Test',
  emoji: '🍽️',
  servingLabel: '1 serving',
  calories: calories,
  protein: 5,
  carbs: 10,
  fat: 2,
);

Widget _app(_DiaryFake diary, _ProfileFake profile) => MultiProvider(
  providers: [
    ChangeNotifierProvider<DiaryViewModel>.value(value: diary),
    ChangeNotifierProvider<ProfileViewModel>.value(value: profile),
  ],
  child: MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: FilledButton(
            onPressed: () => showAddToLogSheet(context, _food()),
            child: const Text('Open add sheet'),
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'serving controls expose actions and announce the current value',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_app(_DiaryFake(), _ProfileFake()));
        await tester.tap(find.text('Open add sheet'));
        await tester.pumpAndSettle();

        final increase = find.byTooltip('Increase servings by 0.5');
        final decrease = find.byTooltip('Decrease servings by 0.5');
        final servings = find.bySemanticsLabel('Servings');
        expect(tester.getSemantics(servings).value, '1.0');
        expect(tester.getSize(increase).shortestSide, greaterThanOrEqualTo(48));
        expect(tester.getSize(decrease).shortestSide, greaterThanOrEqualTo(48));

        await tester.tap(increase);
        await tester.pumpAndSettle();
        expect(tester.getSemantics(servings).value, '1.5');

        await tester.tap(decrease);
        await tester.pumpAndSettle();
        expect(tester.getSemantics(servings).value, '1.0');
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets('requires confirmation and honors cancel and continue', (
    tester,
  ) async {
    final diary = _DiaryFake();
    await tester.pumpWidget(_app(diary, _ProfileFake()));
    await tester.tap(find.text('Open add sheet'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add to log'));
    await tester.pumpAndSettle();

    expect(find.text('Daily target warning'), findsOneWidget);
    expect(
      find.textContaining('100 kcal over target of 2000 kcal'),
      findsOneWidget,
    );
    expect(diary.addCalls, 0);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(diary.addCalls, 0);

    await tester.tap(find.text('Add to log'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue anyway'));
    await tester.pumpAndSettle();
    expect(diary.addCalls, 1);
  });

  testWidgets(
    'adds without a dialog when projected totals stay within target',
    (tester) async {
      final diary = _DiaryFake()..totalCalories = 1000;
      await tester.pumpWidget(_app(diary, _ProfileFake()));
      await tester.tap(find.text('Open add sheet'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add to log'));
      await tester.pumpAndSettle();

      expect(find.text('Daily target warning'), findsNothing);
      expect(diary.addCalls, 1);
    },
  );

  testWidgets(
    'nutrition preview and submit fit a compact phone at large text',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final diary = _DiaryFake()..totalCalories = 1000;
      await tester.pumpWidget(_app(diary, _ProfileFake()));
      await tester.tap(find.text('Open add sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Calories: 200 kcal'), findsOneWidget);
      final submit = find.text('Add to log');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(diary.addCalls, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
