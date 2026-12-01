import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';

import '../../core/app_theme.dart';
import '../../core/app_image_assets.dart';
import '../../models/daily_target_exceedance.dart';
import '../../models/food.dart';
import '../../models/meal_entry.dart';
import '../../models/user_profile.dart';
import '../../viewmodels/diary_viewmodel.dart';
import '../../viewmodels/profile_viewmodel.dart';

/// Labeled progress bar for protein / carbs / fat.
class MacroBar extends StatelessWidget {
  final String label;
  final double value;
  final double target;
  final Color color;

  const MacroBar({
    super.key,
    required this.label,
    required this.value,
    required this.target,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final pct = target == 0 ? 0.0 : (value / target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 8,
            color: color,
            backgroundColor: color.withAlpha(40),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${value.toStringAsFixed(0)} / ${target.toStringAsFixed(0)} g',
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class DiaryLoadStatus extends StatelessWidget {
  const DiaryLoadStatus({
    super.key,
    required this.loading,
    required this.message,
    required this.onRetry,
  });

  final bool loading;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          if (loading)
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          else
            const Icon(Icons.cloud_off_outlined),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
          if (!loading)
            TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    ),
  );
}

class NutrientTargetNotice extends StatelessWidget {
  const NutrientTargetNotice({
    super.key,
    required this.periodLabel,
    required this.calories,
    required this.calorieTarget,
    required this.protein,
    required this.proteinTarget,
    required this.carbs,
    required this.carbsTarget,
    required this.fat,
    required this.fatTarget,
  });

  final String periodLabel;
  final double calories;
  final double calorieTarget;
  final double protein;
  final double proteinTarget;
  final double carbs;
  final double carbsTarget;
  final double fat;
  final double fatTarget;

  @override
  Widget build(BuildContext context) {
    final exceedances = findDailyTargetExceedances(
      calories: calories,
      calorieTarget: calorieTarget,
      protein: protein,
      proteinTarget: proteinTarget,
      carbs: carbs,
      carbsTarget: carbsTarget,
      fat: fat,
      fatTarget: fatTarget,
    );
    if (exceedances.isEmpty) return const SizedBox.shrink();

    final colors = NutritionColors.of(context);
    return Card(
      color: colors.warningContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.info_outline, color: colors.warning),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$periodLabel is above one or more daily targets',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.warning,
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final exceedance in exceedances)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        exceedance.message,
                        style: TextStyle(color: colors.warning),
                      ),
                    ),
                  Text(
                    'Targets are estimates, not medical limits. If you follow a prescribed nutrition plan, use your clinician or dietitian’s guidance.',
                    style: TextStyle(fontSize: 12, color: colors.warning),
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

/// Chip with an icon AND text, so meaning never depends on color alone.
class IndicatorChip extends StatelessWidget {
  final FoodIndicator indicator;
  const IndicatorChip(this.indicator, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = indicator.positive
        ? NutritionColors.of(context).positive
        : NutritionColors.of(context).warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.withAlpha(28),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            indicator.positive ? Icons.check_circle : Icons.info_outline,
            size: 13,
            color: c,
          ),
          const SizedBox(width: 4),
          Text(
            indicator.label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: c,
            ),
          ),
        ],
      ),
    );
  }
}

class FoodTile extends StatelessWidget {
  final Food food;
  final VoidCallback onTap;
  final Widget? trailing;
  final String? subtitleOverride;

  const FoodTile({
    super.key,
    required this.food,
    required this.onTap,
    this.trailing,
    this.subtitleOverride,
  });

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileViewModel>().profile;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: FoodImage(food: food, compact: true),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      food.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleOverride ??
                          'Serving size: ${food.servingLabel} · ${food.formattedNutrient('calories', decimalPlaces: 0, unit: 'kcal')}',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (food.reactionCount > 0)
                      Text(
                        '${food.reactionCount} reactions',
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    FoodCompatibilityWarning(food: food, profile: profile),
                  ],
                ),
              ),
              trailing ?? const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// A consistent placeholder until the user adds a local food image.
class FoodImageFallback extends StatelessWidget {
  final bool compact;

  const FoodImageFallback({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surfaceContainerHighest,
    child: Center(
      child: Icon(
        Icons.restaurant_rounded,
        size: compact ? 22 : 38,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

/// Displays a food image, looking up Commons artwork for USDA foods when needed.
class FoodImage extends StatefulWidget {
  final Food food;
  final bool compact;

  const FoodImage({super.key, required this.food, this.compact = false});

  @override
  State<FoodImage> createState() => _FoodImageState();
}

class _FoodImageState extends State<FoodImage> {
  late Future<FoodSourceImage?> _wikimediaImage;

  @override
  void initState() {
    super.initState();
    _wikimediaImage = _findWikimediaImage(widget.food);
  }

  @override
  void didUpdateWidget(covariant FoodImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.food.id != widget.food.id ||
        oldWidget.food.name != widget.food.name ||
        oldWidget.food.sourceImageUrl != widget.food.sourceImageUrl) {
      _wikimediaImage = _findWikimediaImage(widget.food);
    }
  }

  Future<FoodSourceImage?> _findWikimediaImage(Food food) {
    if (food.source != 'usda' || food.sourceImageUrl != null) {
      return Future.value(null);
    }
    return context.read<FoodRepository>().searchWikimediaImage(food.name);
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.food;
    final compact = widget.compact;
    final path = food.imagePath;
    if (path != null) {
      return _networkImage(
        context.read<FoodRepository>().publicImageUrl(path),
        null,
      );
    }
    if (food.sourceImageUrl != null) {
      return _networkImage(
        food.sourceImageUrl!,
        _openFoodFactsImageCredit(food),
      );
    }
    if (food.source == 'usda') {
      return FutureBuilder<FoodSourceImage?>(
        future: _wikimediaImage,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            debugPrint(
              'Wikimedia Commons image lookup failed: ${snapshot.error}',
            );
            return _assetImage(food.name, compact);
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          final image = snapshot.data;
          return image == null
              ? _assetImage(food.name, compact)
              : _networkImage(image.url, image.attribution);
        },
      );
    }
    return _assetImage(food.name, compact);
  }

  String? _openFoodFactsImageCredit(Food food) {
    if (food.source != 'openfoodfacts' || food.externalId == null) return null;
    return 'Open Food Facts product image. Product page: '
        'https://world.openfoodfacts.org/product/${food.externalId}';
  }

  // Compact food photos occupy slots up to 56 logical pixels wide.
  int? get _thumbnailDecodeWidth => widget.compact
      ? (56 * MediaQuery.devicePixelRatioOf(context)).ceil()
      : null;

  Widget _networkImage(String url, String? attribution) => Semantics(
    button: attribution != null && !widget.compact,
    label: attribution != null && !widget.compact
        ? 'Food photo. Tap for image credit and license.'
        : null,
    child: GestureDetector(
      onTap: attribution == null || widget.compact
          ? null
          : () => _showImageAttribution(attribution),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.compact ? 12 : 16),
        child: Image.network(
          url,
          cacheWidth: _thumbnailDecodeWidth,
          fit: BoxFit.cover,
          errorBuilder: (_, _, error) {
            debugPrint('Food image failed to load: $error');
            return FoodImageFallback(compact: widget.compact);
          },
        ),
      ),
    ),
  );

  Widget _assetImage(String name, bool compact) => ClipRRect(
    borderRadius: BorderRadius.circular(compact ? 12 : 16),
    child: Image.asset(
      AppImageAssets.foodPath(name),
      cacheWidth: _thumbnailDecodeWidth,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => FoodImageFallback(compact: compact),
    ),
  );

  Future<void> _showImageAttribution(String attribution) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Image credit and license'),
      content: SelectableText(attribution),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Displays a supplied meal-category image, or the same explicit placeholder.
class MealCategoryImage extends StatelessWidget {
  final String category;
  final bool compact;

  const MealCategoryImage({
    super.key,
    required this.category,
    this.compact = true,
  });

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(compact ? 12 : 16),
    child: Image.asset(
      AppImageAssets.mealCategoryPaths[category]!,
      cacheWidth: compact
          ? (48 * MediaQuery.devicePixelRatioOf(context)).ceil()
          : null,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => FoodImageFallback(compact: compact),
    ),
  );
}

/// Identifies foods that conflict with the user's saved diet or allergies.
class FoodCompatibilityWarning extends StatelessWidget {
  final Food food;
  final UserProfile profile;

  const FoodCompatibilityWarning({
    super.key,
    required this.food,
    required this.profile,
  });

  @override
  Widget build(BuildContext context) {
    final allergyMatches = food.allergens
        .where((allergen) => profile.allergies.contains(allergen))
        .toList();
    final foodText = '${food.name} ${food.description}'.toLowerCase();
    final specifiedMatches = profile.allergies
        .where(
          (allergy) =>
              !allergyMatches.contains(allergy) &&
              foodText.contains(allergy.toLowerCase()),
        )
        .toList();
    final dietConflict =
        profile.diet != DietPreference.none &&
        !food.dietTags.contains(profile.diet.name) &&
        !(profile.diet == DietPreference.vegetarian &&
            food.dietTags.contains('vegan'));
    if (allergyMatches.isEmpty && specifiedMatches.isEmpty && !dietConflict) {
      return const SizedBox.shrink();
    }

    final labels = <String>[
      if (allergyMatches.isNotEmpty) 'Contains: ${allergyMatches.join(', ')}',
      if (specifiedMatches.isNotEmpty)
        'Matches allergy: ${specifiedMatches.join(', ')}',
      if (dietConflict) 'Not marked ${profile.diet.label.toLowerCase()}',
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: NutritionColors.of(context).warningContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.warning_amber_rounded,
              size: 14,
              color: NutritionColors.of(context).warning,
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                labels.join(' · '),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: NutritionColors.of(context).warning,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet used from Food detail, For You and Log: pick meal + servings.
Future<void> showAddToLogSheet(
  BuildContext context,
  Food food, {
  MealType initial = MealType.snack,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: _AddToLogSheet(food: food, initial: initial),
    ),
  );
}

class _AddToLogSheet extends StatefulWidget {
  final Food food;
  final MealType initial;
  const _AddToLogSheet({required this.food, required this.initial});

  @override
  State<_AddToLogSheet> createState() => _AddToLogSheetState();
}

class _AddToLogSheetState extends State<_AddToLogSheet> {
  late MealType _type = widget.initial;
  double _servings = 1;
  bool _adding = false;

  @override
  Widget build(BuildContext context) {
    final f = widget.food;
    final hasIncompleteNutrition =
        f.hasIncompleteNutrition ||
        context.watch<DiaryViewModel>().hasIncompleteNutrition;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Log this food',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: FoodImage(food: f, compact: true),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            f.servingLabel,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader('How much?'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      tooltip: 'Decrease servings by 0.5',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: _servings > 0.5
                          ? () => setState(() => _servings -= 0.5)
                          : null,
                      icon: const Icon(Icons.remove),
                    ),
                    Flexible(
                      child: SizedBox(
                        width: 120,
                        child: Semantics(
                          label: 'Servings',
                          value: _servings.toStringAsFixed(1),
                          liveRegion: true,
                          excludeSemantics: true,
                          child: Column(
                            children: [
                              Text(
                                _servings.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Text(
                                'servings',
                                style: TextStyle(fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Increase servings by 0.5',
                      constraints: const BoxConstraints(
                        minWidth: 48,
                        minHeight: 48,
                      ),
                      onPressed: () => setState(() => _servings += 0.5),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const SectionHeader('Add to'),
            Wrap(
              spacing: 8,
              children: MealType.values
                  .map(
                    (t) => ChoiceChip(
                      label: Text(t.label),
                      selected: _type == t,
                      onSelected: (_) => setState(() => _type = t),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            const SectionHeader('Nutrition preview'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final nutrient in DailyTargetNutrient.values)
                  Chip(
                    label: Text(
                      '${nutrient.label}: ${f.isNutrientAvailable(nutrient.key) ? '${(_nutrientAmount(f, nutrient) * _servings).toStringAsFixed(nutrient == DailyTargetNutrient.calories ? 0 : 1)} ${nutrient.unit}' : 'Unavailable'}',
                    ),
                  ),
              ],
            ),
            if (hasIncompleteNutrition) ...[
              const SizedBox(height: 8),
              Text(
                'Some nutrition information is unavailable, so daily target checks may be incomplete.',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _adding ? null : _addToLog,
              child: Text(_adding ? 'Please wait...' : 'Add to log'),
            ),
          ],
        ),
      ),
    );
  }

  double _nutrientAmount(Food food, DailyTargetNutrient nutrient) =>
      switch (nutrient) {
        DailyTargetNutrient.calories => food.calories,
        DailyTargetNutrient.protein => food.protein,
        DailyTargetNutrient.carbs => food.carbs,
        DailyTargetNutrient.fat => food.fat,
      };

  Future<void> _addToLog() async {
    setState(() => _adding = true);
    final f = widget.food;
    final diary = context.read<DiaryViewModel>();
    final profile = context.read<ProfileViewModel>().profile;
    final availableNutrients = DailyTargetNutrient.values
        .where((nutrient) => f.isNutrientAvailable(nutrient.key))
        .toSet();
    final exceedances = findDailyTargetExceedances(
      calories: diary.totalCalories + f.calories * _servings,
      calorieTarget: profile.calorieTarget,
      protein: diary.totalProtein + f.protein * _servings,
      proteinTarget: profile.proteinTarget,
      carbs: diary.totalCarbs + f.carbs * _servings,
      carbsTarget: profile.carbsTarget,
      fat: diary.totalFat + f.fat * _servings,
      fatTarget: profile.fatTarget,
      available: availableNutrients,
    );

    try {
      if (exceedances.isNotEmpty) {
        final shouldContinue = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Daily target warning'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'After adding this serving, your estimated totals would be above these daily targets:',
                  ),
                  const SizedBox(height: 12),
                  for (final exceedance in exceedances)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(exceedance.message),
                    ),
                  const Text(
                    'Targets are estimates, not medical limits. Would you like to add this food anyway?',
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Continue anyway'),
              ),
            ],
          ),
        );
        if (!mounted || shouldContinue != true) return;
      }

      final added = await diary.add(f, _type, _servings);
      if (!mounted) return;
      if (added) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              diary.error == null
                  ? '${f.name} added to ${_type.label}'
                  : '${f.name} was added, but your log could not refresh. Use Retry to reload it.',
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not add this food. Check your connection and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _adding = false);
    }
  }
}
