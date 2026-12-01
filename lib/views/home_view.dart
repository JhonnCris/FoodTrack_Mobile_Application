import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../models/meal_entry.dart';
import '../viewmodels/diary_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import '../viewmodels/recommendation_viewmodel.dart';
import 'reports_view.dart';
import 'widgets/common_widgets.dart';

class HomeView extends StatelessWidget {
  /// Lets the Home tab jump to other tabs (Log / For You).
  final void Function(int index) onGoToTab;
  const HomeView({super.key, required this.onGoToTab});

  @override
  Widget build(BuildContext context) {
    final diary = context.watch<DiaryViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    final colors = Theme.of(context).colorScheme;
    final recs = context.watch<RecommendationViewModel>().items;

    final useVerticalLayout =
        MediaQuery.textScalerOf(context).scale(16) > 18 ||
        MediaQuery.sizeOf(context).width < 360;
    final remaining = profile.calorieTarget - diary.totalCalories;
    final pct = (diary.totalCalories / profile.calorieTarget).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: Text('Hi, ${profile.name}'),
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: () => onGoToTab(4),
            icon: const Icon(Icons.account_circle_outlined),
          ),
        ],
      ),
      body: diary.error != null && diary.entries.isEmpty
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: DiaryLoadStatus(
                loading: diary.loading,
                message: diary.error!,
                onRetry: diary.load,
              ),
            )
          : diary.loading && diary.entries.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                if (diary.error != null)
                  DiaryLoadStatus(
                    loading: diary.loading,
                    message: diary.error!,
                    onRetry: diary.load,
                  ),
                if (diary.hasIncompleteNutrition)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(14),
                      child: Text(
                        'Some logged foods have missing nutrient values. Daily totals include only available data.',
                      ),
                    ),
                  ),
                if (diary.hasIncompleteNutrition) const SizedBox(height: 12),
                NutrientTargetNotice(
                  periodLabel: "Today's intake",
                  calories: diary.totalCalories,
                  calorieTarget: profile.calorieTarget,
                  protein: diary.totalProtein,
                  proteinTarget: profile.proteinTarget,
                  carbs: diary.totalCarbs,
                  carbsTarget: profile.carbsTarget,
                  fat: diary.totalFat,
                  fatTarget: profile.fatTarget,
                ),
                const SizedBox(height: 12),
                Card(
                  color: colors.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: DefaultTextStyle.merge(
                      style: TextStyle(color: colors.onPrimaryContainer),
                      child: Row(
                        children: [
                          if (!useVerticalLayout) ...[
                            SizedBox.square(
                              dimension: 104,
                              child: Stack(
                                alignment: Alignment.center,
                                fit: StackFit.expand,
                                children: [
                                  CircularProgressIndicator(
                                    value: pct,
                                    strokeWidth: 8,
                                    strokeCap: StrokeCap.round,
                                    color: colors.primary,
                                    backgroundColor: colors.primary.withValues(
                                      alpha: .18,
                                    ),
                                  ),
                                  Center(
                                    child: Text(
                                      diary.totalCalories.toStringAsFixed(0),
                                      style: const TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 18),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Calories today',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${remaining.abs().round()} kcal ${remaining >= 0 ? 'remaining' : 'over target'}',
                                  style: const TextStyle(
                                    fontSize: 23,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${diary.totalCalories.round()} of ${profile.calorieTarget.round()} kcal logged',
                                ),
                                if (profile.targetsAreEstimated)
                                  const Text('Estimated target'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader('Macros'),
                        MacroBar(
                          label: 'Protein',
                          value: diary.totalProtein,
                          target: profile.proteinTarget,
                          color: NutritionColors.of(context).protein,
                        ),
                        const SizedBox(height: 10),
                        MacroBar(
                          label: 'Carbs',
                          value: diary.totalCarbs,
                          target: profile.carbsTarget,
                          color: NutritionColors.of(context).carbs,
                        ),
                        const SizedBox(height: 10),
                        MacroBar(
                          label: 'Fat',
                          value: diary.totalFat,
                          target: profile.fatTarget,
                          color: NutritionColors.of(context).fat,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => onGoToTab(2),
                  icon: const Icon(Icons.add),
                  label: const Text('Log food'),
                ),
                const SizedBox(height: 20),

                // Meals summary
                const SectionHeader('Today\'s meals'),
                ...MealType.values.map(
                  (t) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: ListTile(
                        leading: SizedBox(
                          width: 40,
                          height: 40,
                          child: MealCategoryImage(category: t.name),
                        ),
                        title: Text(
                          t.label,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text('${diary.entriesFor(t).length} items'),
                        trailing: Text(
                          '${diary.caloriesFor(t).toStringAsFixed(0)} kcal',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        onTap: () => onGoToTab(2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Recommendation preview
                SectionHeader(
                  'For you',
                  action: 'See all',
                  onAction: () => onGoToTab(3),
                ),
                if (recs.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Complete your profile to get recommendations.',
                      ),
                    ),
                  )
                else if (useVerticalLayout)
                  for (final recommendation in recs.take(5))
                    FoodTile(
                      food: recommendation.food,
                      onTap: () => onGoToTab(3),
                    )
                else
                  SizedBox(
                    height: 150,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: recs.length.clamp(0, 5),
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (_, i) {
                        final r = recs[i];
                        return SizedBox(
                          width: 150,
                          child: Card(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => onGoToTab(3),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: FoodImage(
                                        food: r.food,
                                        compact: true,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      r.food.name,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      '${r.food.calories.toStringAsFixed(0)} kcal',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 16),

                // Weekly report shortcut
                Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.bar_chart_rounded,
                      color: NutritionColors.of(context).positive,
                    ),
                    title: const Text(
                      'Weekly report',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('See your calorie trend'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ReportsView()),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
