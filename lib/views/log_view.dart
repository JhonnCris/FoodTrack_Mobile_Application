import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/food.dart';
import '../models/meal_entry.dart';
import '../viewmodels/diary_viewmodel.dart';
import '../viewmodels/food_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import 'food_history_sheet.dart';
import 'widgets/common_widgets.dart';

enum _LogSection { today, history }

class LogView extends StatefulWidget {
  const LogView({super.key});

  @override
  State<LogView> createState() => _LogViewState();
}

class _LogViewState extends State<LogView> {
  _LogSection _section = _LogSection.today;

  @override
  Widget build(BuildContext context) {
    final diary = context.watch<DiaryViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;

    final showingHistory = _section == _LogSection.history;
    final todayBody = diary.error != null && diary.entries.isEmpty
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
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  MaterialLocalizations.of(context)
                      .formatFullDate(DateTime.now()),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              if (diary.error != null)
                DiaryLoadStatus(
                  loading: diary.loading,
                  message: diary.error!,
                  onRetry: diary.load,
                ),
              if (diary.favoritesError != null)
                DiaryLoadStatus(
                  loading: diary.loading,
                  message:
                      '${diary.favoritesError} Your meals are still available.',
                  onRetry: diary.load,
                ),
              if (diary.hasIncompleteNutrition)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Some foods have incomplete nutrition data; their missing values are not included in daily totals.',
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
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Daily total',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${diary.totalCalories.round()} / ${profile.calorieTarget.round()} kcal',
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: profile.calorieTarget > 0
                            ? (diary.totalCalories / profile.calorieTarget)
                                  .clamp(0.0, 1.0)
                            : 0,
                      ),
                    ],
                  ),
                ),
              ),
              for (final type in MealType.values) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              type.label,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${diary.caloriesFor(type).round()} kcal',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _openPicker(context, type),
                        icon: const Icon(Icons.add),
                        label: const Text('Add'),
                      ),
                    ],
                  ),
                ),
                if (diary.entriesFor(type).isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Nothing logged yet',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  ...diary
                      .entriesFor(type)
                      .map(
                        (e) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _EntryTile(entry: e),
                        ),
                      ),
              ],
            ],
          );

    return Scaffold(
      appBar: AppBar(title: const Text('Daily log')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<_LogSection>(
                segments: const [
                  ButtonSegment(value: _LogSection.today, label: Text('Today')),
                  ButtonSegment(
                    value: _LogSection.history,
                    label: Text('History'),
                  ),
                ],
                selected: {_section},
                onSelectionChanged: (selection) =>
                    setState(() => _section = selection.single),
              ),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: showingHistory ? 1 : 0,
              sizing: StackFit.expand,
              children: [
                TickerMode(enabled: !showingHistory, child: todayBody),
                if (showingHistory) const FoodHistoryPane(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: showingHistory
          ? null
          : FloatingActionButton.extended(
              heroTag: 'log-add-food',
              onPressed: () => _openPicker(context, MealType.snack),
              icon: const Icon(Icons.add),
              label: const Text('Add food'),
            ),
    );
  }

  void _openPicker(BuildContext context, MealType type) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _FoodPickerSheet(type: type),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final MealEntry entry;
  const _EntryTile({required this.entry});

  @override
  Widget build(BuildContext context) {
    final diary = context.read<DiaryViewModel>();
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(
          Icons.delete,
          color: Theme.of(context).colorScheme.onErrorContainer,
        ),
      ),
      confirmDismiss: (_) async {
        final removed = await diary.remove(entry.id);
        if (!context.mounted) return false;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              removed
                  ? '${entry.food.name} removed'
                  : 'Could not remove ${entry.food.name}. Please try again.',
            ),
          ),
        );
        return removed;
      },
      child: FoodTile(
        food: entry.food,
        subtitleOverride:
            '${entry.servings.toStringAsFixed(entry.servings == entry.servings.roundToDouble() ? 0 : 1)} serving${entry.servings == 1 ? '' : 's'} (${entry.food.servingLabel}) · ${entry.food.formattedNutrient('calories', decimalPlaces: 0, unit: 'kcal')}${entry.food.hasIncompleteNutrition ? ' · Some nutrition unavailable' : ''}',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Decrease servings by 0.5',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: () => _changeServings(context, entry.servings - 0.5),
            ),
            IconButton(
              tooltip: 'Increase servings by 0.5',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => _changeServings(context, entry.servings + 0.5),
            ),
          ],
        ),
        onTap: () {},
      ),
    );
  }

  Future<void> _changeServings(BuildContext context, double servings) async {
    final updated = await context.read<DiaryViewModel>().updateServings(
      entry.id,
      servings,
    );
    if (!context.mounted || updated) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Could not update servings. Check your connection and try again.',
        ),
      ),
    );
  }
}

class _FoodPickerSheet extends StatelessWidget {
  final MealType type;
  const _FoodPickerSheet({required this.type});

  @override
  Widget build(BuildContext context) {
    final foodVm = context.watch<FoodViewModel>();
    final diary = context.watch<DiaryViewModel>();
    final showShortcuts = foodVm.query.isEmpty && foodVm.category == 'All';

    Widget list(String title, List<Food> foods) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        ...foods.map(
          (f) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FoodTile(
              food: f,
              trailing: Icon(
                Icons.add_circle,
                color: Theme.of(context).colorScheme.primary,
              ),
              onTap: () {
                Navigator.pop(context);
                showAddToLogSheet(context, f, initial: type);
              },
            ),
          ),
        ),
      ],
    );

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, controller) => Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Add to ${type.label}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              onChanged: foodVm.setQuery,
              decoration: const InputDecoration(
                hintText: 'Search foods',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            Expanded(
              child: ListView(
                controller: controller,
                children: [
                  if (showShortcuts && diary.favoriteFoods.isNotEmpty)
                    list('Favorites', diary.favoriteFoods),
                  if (showShortcuts && diary.recentFoods.isNotEmpty)
                    list('Recent', diary.recentFoods.take(5).toList()),
                  list(showShortcuts ? 'All foods' : 'Results', foodVm.results),
                  if (foodVm.error != null)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextButton(
                        onPressed: foodVm.results.isEmpty
                            ? foodVm.load
                            : foodVm.loadMore,
                        child: Text(foodVm.error!),
                      ),
                    )
                  else if (foodVm.hasMore || foodVm.loadingMore)
                    Center(
                      child: TextButton(
                        onPressed: foodVm.loadingMore ? null : foodVm.loadMore,
                        child: foodVm.loadingMore
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Load more foods'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
