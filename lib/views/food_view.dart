import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';

import '../data/food_repository.dart';
import '../models/food.dart';
import '../models/recipe_nutrition.dart';
import '../viewmodels/diary_viewmodel.dart';
import '../viewmodels/food_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import '../viewmodels/reaction_viewmodel.dart';
import '../viewmodels/recommendation_viewmodel.dart';
import 'food_history_sheet.dart';
import 'widgets/common_widgets.dart';

class FoodView extends StatelessWidget {
  const FoodView({super.key});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FoodViewModel>();
    final source = vm.onlineSource;
    final visibleFoods = vm.results;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Food database'),
        actions: [
          IconButton(
            tooltip: 'Saved foods',
            icon: const Icon(Icons.favorite_border_rounded),
            onPressed: () => showFoodHistorySheet(context, showFavorites: true),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              onChanged: (query) => vm.setQuery(query, keepOnlineSource: true),
              onSubmitted: (_) {
                if (source != null) vm.searchOnline(source);
              },
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: switch (source) {
                  'openfoodfacts' => 'Search products or enter a barcode',
                  'usda' => 'Search USDA foods',
                  _ => 'Search the food catalog',
                },
                prefixIcon: const Icon(Icons.search),
                suffixIcon: source == null
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.arrow_forward_rounded),
                        tooltip: 'Search selected source',
                        onPressed: vm.onlineLoading
                            ? null
                            : () => vm.searchOnline(source),
                      ),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                ChoiceChip(
                  avatar: const Icon(Icons.storage_outlined),
                  label: const Text('Catalog'),
                  selected: vm.onlineSource == null,
                  onSelected: (_) => vm.showCatalog(),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Open Food Facts'),
                  selected: vm.onlineSource == 'openfoodfacts',
                  onSelected: vm.onlineLoading
                      ? null
                      : (_) => vm.searchOnline('openfoodfacts'),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('USDA'),
                  selected: vm.onlineSource == 'usda',
                  onSelected: vm.onlineLoading
                      ? null
                      : (_) => vm.searchOnline('usda'),
                ),
              ],
            ),
          ),
          if (vm.onlineSource == null)
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(16) + 34,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: vm.categories.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final c = vm.categories[i];
                  return ChoiceChip(
                    label: Text(c),
                    selected: vm.category == c,
                    onSelected: (_) => vm.setCategory(c),
                  );
                },
              ),
            ),
          if (vm.onlineSource == 'openfoodfacts')
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Open Food Facts data is provided under the ODbL.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          Expanded(
            child: vm.onlineLoading
                ? const Center(child: CircularProgressIndicator())
                : vm.onlineError != null
                ? _FoodLoadError(
                    message: vm.onlineError!,
                    onRetry: () => vm.searchOnline(vm.onlineSource!),
                  )
                : vm.onlineSource != null
                ? vm.onlineResults.isEmpty
                      ? _EmptyState(query: vm.query, online: true)
                      : ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: vm.onlineResults.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (_, index) {
                            final food = vm.onlineResults[index];
                            return FoodTile(
                              food: food,
                              onTap: () => _selectOnlineFood(context, food),
                              trailing: IconButton(
                                tooltip: 'Save food',
                                icon: const Icon(Icons.download_outlined),
                                onPressed: () =>
                                    _selectOnlineFood(context, food),
                              ),
                            );
                          },
                        )
                : vm.loading
                ? const Center(child: CircularProgressIndicator())
                : vm.error != null && vm.results.isEmpty
                ? _FoodLoadError(message: vm.error!, onRetry: vm.load)
                : vm.results.isEmpty
                ? _EmptyState(query: vm.query)
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount:
                        1 +
                        visibleFoods.length +
                        (vm.onlineSource == null &&
                                (vm.error != null ||
                                    vm.hasMore ||
                                    vm.loadingMore)
                            ? 1
                            : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      if (index == 0) {
                        return SectionHeader(
                          vm.query.trim().isEmpty
                              ? 'Browse foods'
                              : 'Catalog results',
                        );
                      }
                      final i = index - 1;
                      if (i == visibleFoods.length) {
                        if (vm.error != null) {
                          return _FoodLoadError(
                            message: vm.error!,
                            onRetry: vm.loadMore,
                          );
                        }
                        return Center(
                          child: TextButton(
                            onPressed: vm.loadingMore ? null : vm.loadMore,
                            child: vm.loadingMore
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Load more foods'),
                          ),
                        );
                      }
                      final f = visibleFoods[i];
                      return FoodTile(
                        food: f,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FoodDetailView(food: f),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'food-create-from-ingredients',
        onPressed: () => _showPostOptions(context),
        icon: const Icon(Icons.add),
        label: const Text('Post a food'),
      ),
    );
  }

  Future<void> _selectOnlineFood(BuildContext context, Food candidate) async {
    try {
      final saved = await context.read<FoodViewModel>().saveExternalFood(
        candidate,
      );
      if (!context.mounted) return;
      final recommendations = context.read<RecommendationViewModel>();
      recommendations.addCustomFood(saved);
      await recommendations.generate(
        context.read<ProfileViewModel>().profile,
        context.read<DiaryViewModel>(),
        trigger: 'manual',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${saved.name} added to the shared catalog.')),
      );
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => FoodDetailView(food: saved)),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save this food: $error')),
      );
    }
  }

  void _showCustomFoodSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _CustomFoodSheet(),
    );
  }

  void _showManualFoodSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _ManualFoodSheet(),
    );
  }

  void _showPostOptions(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.restaurant_menu),
              title: const Text('Calculate from ingredients'),
              subtitle: const Text(
                'Nutrition is estimated per recipe serving.',
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _showCustomFoodSheet(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit_note),
              title: const Text('Post a food'),
              subtitle: const Text(
                'Look up nutrition online, or enter it manually if no match is found.',
              ),
              onTap: () {
                Navigator.pop(sheetContext);
                _showManualFoodSheet(context);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.query, this.online = false});

  final bool online;

  final String query;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.search_off,
          size: 48,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 8),
        Text(query.isEmpty ? 'No foods available' : 'No matches for “$query”'),
        const SizedBox(height: 4),
        Text(
          online
              ? 'Enter a food name and search the selected source.'
              : 'Try a different search or create a meal from ingredients.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    ),
  );
}

class _FoodLoadError extends StatelessWidget {
  const _FoodLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, size: 40),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

class FoodDetailView extends StatelessWidget {
  final Food food;
  const FoodDetailView({super.key, required this.food});

  @override
  Widget build(BuildContext context) {
    final diary = context.watch<DiaryViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    final alternatives = context
        .watch<RecommendationViewModel>()
        .items
        .where((recommendation) => recommendation.food.id != food.id)
        .take(2)
        .toList();
    final fav = diary.isFavorite(food);

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(food.name),
        actions: [
          if (food.source == 'user' &&
              food.imagePath == null &&
              food.createdBy == context.read<FoodRepository>().currentUserId)
            IconButton(
              tooltip: 'Add food photo',
              icon: const Icon(Icons.add_a_photo_outlined),
              onPressed: () => _addFoodPhoto(context, food),
            ),
          IconButton(
            tooltip: 'Report food',
            icon: const Icon(Icons.flag_outlined),
            onPressed: () => _reportFood(context, food),
          ),
          IconButton(
            tooltip: fav ? 'Remove favorite' : 'Add favorite',
            icon: Icon(fav ? Icons.favorite : Icons.favorite_border),
            onPressed: () async {
              final updated = await diary.toggleFavorite(food);
              if (!context.mounted || updated) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Could not update favorites. Check your connection and try again.',
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            height: 180,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: FoodImage(food: food),
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Serving size: ${food.servingLabel}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Center(
            child: FoodCompatibilityWarning(food: food, profile: profile),
          ),
          const SizedBox(height: 8),
          _FoodReactionControls(foodId: food.id),
          if (food.source == 'openfoodfacts')
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Product information from Open Food Facts (ODbL).',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
            ),
          const SizedBox(height: 16),
          if (food.indicators.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'What stands out',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: food.indicators.map(IndicatorChip.new).toList(),
                    ),
                    const SizedBox(height: 6),
                    for (final indicator in food.indicators)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          '${indicator.label}: ${indicator.explanation}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      'Indicators use the listed serving size and describe nutrients, not whether a food is universally healthy or unhealthy.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (food.description.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(food.description),
          ],
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  row(
                    'Calories',
                    food.formattedNutrient(
                      'calories',
                      decimalPlaces: 0,
                      unit: 'kcal',
                    ),
                  ),
                  const Divider(),
                  row(
                    'Protein',
                    food.formattedNutrient(
                      'protein',
                      decimalPlaces: 1,
                      unit: 'g',
                    ),
                  ),
                  row(
                    'Carbs',
                    food.formattedNutrient(
                      'carbs',
                      decimalPlaces: 1,
                      unit: 'g',
                    ),
                  ),
                  row(
                    'Fat',
                    food.formattedNutrient('fat', decimalPlaces: 1, unit: 'g'),
                  ),
                  const Divider(),
                  row(
                    'Fiber',
                    food.formattedNutrient(
                      'fiber',
                      decimalPlaces: 1,
                      unit: 'g',
                    ),
                  ),
                  row(
                    'Sugar',
                    food.formattedNutrient(
                      'sugar',
                      decimalPlaces: 1,
                      unit: 'g',
                    ),
                  ),
                  row(
                    'Sodium',
                    food.formattedNutrient(
                      'sodium',
                      decimalPlaces: 0,
                      unit: 'mg',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (food.allergens.isNotEmpty)
            Text(
              'Recorded allergens: ${food.allergens.join(', ')}',
              style: TextStyle(color: NutritionColors.of(context).warning),
            ),
          const SizedBox(height: 4),
          Text(
            'Nutrition and allergen details are ${food.isVerified ? 'reviewed' : 'unverified'} '
            'and may vary by brand and preparation. An empty allergen list does not '
            'mean the food is allergen-free.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (food.nutritionSourceName != null ||
              food.allergenSourceName != null ||
              food.reviewedAt != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Data provenance',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (food.nutritionSourceName != null)
                      SelectableText(
                        'Nutrition source: ${food.nutritionSourceName}'
                        '${food.nutritionSourceUrl == null ? '' : '\n${food.nutritionSourceUrl}'}',
                      ),
                    if (food.allergenSourceName != null)
                      SelectableText(
                        'Allergen source: ${food.allergenSourceName}'
                        '${food.allergenSourceUrl == null ? '' : '\n${food.allergenSourceUrl}'}',
                      ),
                    if (food.reviewedAt != null)
                      Text(
                        'Reviewed: ${food.reviewedAt!.toLocal().toString().split(' ').first}',
                      ),
                  ],
                ),
              ),
            ),
          ],
          if (alternatives.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text(
              'Other ideas for you',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              child: Text(
                'Based on your saved goal and food preferences. Check each food’s details and label before choosing.',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            ...alternatives.map(
              (recommendation) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FoodTile(
                  food: recommendation.food,
                  subtitleOverride:
                      '${recommendation.food.servingLabel} · ${recommendation.food.formattedNutrient('calories', decimalPlaces: 0, unit: 'kcal')}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FoodDetailView(food: recommendation.food),
                    ),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => showAddToLogSheet(context, food),
            icon: const Icon(Icons.add),
            label: const Text('Add to log'),
          ),
        ],
      ),
    );
  }

  Future<void> _reportFood(BuildContext context, Food food) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Report this food'),
        children: [
          for (final reason in const [
            'Incorrect nutrition information',
            'Possible duplicate food',
            'Inappropriate or misleading content',
          ])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, reason),
              child: Text(reason),
            ),
        ],
      ),
    );
    if (reason == null || !context.mounted) return;
    try {
      await context.read<FoodViewModel>().reportFood(food.id, reason);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thanks. Your report was submitted.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not submit report: $error')),
      );
    }
  }

  Future<void> _addFoodPhoto(BuildContext context, Food food) async {
    try {
      final photo = await _chooseFoodPhoto();
      if (photo == null || !context.mounted) return;
      final updated = await context.read<FoodViewModel>().addFoodPhoto(
        food: food,
        bytes: photo.bytes,
        contentType: photo.contentType,
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Food photo uploaded.')));
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => FoodDetailView(food: updated)),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not upload the photo: $error')),
      );
    }
  }
}

class _FoodReactionControls extends StatefulWidget {
  const _FoodReactionControls({required this.foodId});

  final String foodId;

  @override
  State<_FoodReactionControls> createState() => _FoodReactionControlsState();
}

class _FoodReactionControlsState extends State<_FoodReactionControls> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<ReactionViewModel>().loadFood(widget.foodId);
    });
  }

  @override
  void didUpdateWidget(covariant _FoodReactionControls oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.foodId != widget.foodId) {
      context.read<ReactionViewModel>().loadFood(widget.foodId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reactions = context.watch<ReactionViewModel>();
    return Column(
      children: [
        OutlinedButton.icon(
          onPressed: reactions.loading ? null : reactions.toggle,
          icon: Icon(
            reactions.reacted ? Icons.thumb_up : Icons.thumb_up_outlined,
          ),
          label: Text('Helpful · ${reactions.count}'),
        ),
        if (reactions.error != null)
          Text(
            reactions.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }
}

/// Builds a custom recipe from foods with known catalog nutrition.
class _CustomFoodSheet extends StatefulWidget {
  const _CustomFoodSheet();

  @override
  State<_CustomFoodSheet> createState() => _CustomFoodSheetState();
}

class _CustomFoodSheetState extends State<_CustomFoodSheet> {
  final _name = TextEditingController();
  final _recipeServings = TextEditingController(text: '1');
  final List<_RecipeIngredientDraft> _ingredients = [];
  Uint8List? _photoBytes;
  String? _photoContentType;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _recipeServings.dispose();
    for (final ingredient in _ingredients) {
      ingredient.dispose();
    }
    super.dispose();
  }

  double? get _yield => double.tryParse(_recipeServings.text.trim());

  bool get _canEstimate {
    final yieldCount = _yield;
    return _ingredients.isNotEmpty &&
        _ingredients.every(
          (ingredient) => !ingredient.food.hasIncompleteNutrition,
        ) &&
        yieldCount != null &&
        yieldCount.isFinite &&
        yieldCount > 0 &&
        _ingredients.every((ingredient) {
          final amount = ingredient.amount;
          return amount != null && amount.isFinite && amount > 0;
        });
  }

  RecipeNutrition? get _nutrition {
    if (!_canEstimate) return null;
    return RecipeNutrition.fromIngredients(
      _ingredients.map(
        (ingredient) => RecipeIngredient(
          food: ingredient.food,
          servings: ingredient.amount!,
        ),
      ),
      recipeServings: _yield!,
    );
  }

  Future<void> _addIngredient() async {
    final foodViewModel = context.read<FoodViewModel>();
    if (foodViewModel.loading) {
      _showMessage('Loading the food catalog. Try again in a moment.');
      return;
    }
    if (foodViewModel.foods.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The food catalog is not available. Check your connection and try again.',
          ),
        ),
      );
      return;
    }

    final food = await showDialog<Food>(
      context: context,
      builder: (dialogContext) {
        var query = '';
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final normalizedQuery = query.trim().toLowerCase();
            final foods = foodViewModel.foods
                .where(
                  (item) =>
                      normalizedQuery.isEmpty ||
                      item.name.toLowerCase().contains(normalizedQuery),
                )
                .toList();
            return AlertDialog(
              title: const Text('Choose an ingredient'),
              content: SizedBox(
                width: 420,
                height: 420,
                child: Column(
                  children: [
                    TextField(
                      autofocus: true,
                      onChanged: (value) => setDialogState(() => query = value),
                      decoration: const InputDecoration(
                        hintText: 'Search catalog',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: foods.isEmpty
                          ? const Center(
                              child: Text('No matching ingredients.'),
                            )
                          : ListView.builder(
                              itemCount: foods.length,
                              itemBuilder: (_, index) {
                                final food = foods[index];
                                return ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(food.name),
                                  subtitle: Text(
                                    '${food.servingLabel} · ${food.formattedNutrient('calories', decimalPlaces: 0, unit: 'kcal')}',
                                  ),
                                  onTap: () =>
                                      Navigator.of(dialogContext).pop(food),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
              ],
            );
          },
        );
      },
    );
    if (!mounted || food == null) return;
    setState(() {
      _ingredients.add(
        _RecipeIngredientDraft(
          food: food,
          amountController: TextEditingController(text: '1'),
        ),
      );
    });
  }

  Future<void> _saveRecipe() async {
    final name = _name.text.trim();
    final yieldCount = _yield;
    if (name.isEmpty) {
      _showMessage('Add a name for your meal.');
      return;
    }
    if (_ingredients.isEmpty) {
      _showMessage('Add at least one ingredient.');
      return;
    }
    if (_ingredients.any(
      (ingredient) => ingredient.food.hasIncompleteNutrition,
    )) {
      _showMessage(
        'Replace ingredients with incomplete nutrition data before saving.',
      );
      return;
    }
    if (yieldCount == null || !yieldCount.isFinite || yieldCount <= 0) {
      _showMessage('Enter how many servings the recipe makes.');
      return;
    }
    if (!_ingredients.every((ingredient) {
      final amount = ingredient.amount;
      return amount != null && amount.isFinite && amount > 0;
    })) {
      _showMessage('Enter a valid amount for every ingredient.');
      return;
    }

    setState(() => _saving = true);
    List<Food> possibleDuplicates;
    try {
      possibleDuplicates = await context.read<FoodViewModel>().findSimilarFoods(
        name,
      );
    } catch (error) {
      if (mounted) setState(() => _saving = false);
      _showMessage('Could not check for similar foods: $error');
      return;
    }
    if (!mounted) return;
    if (possibleDuplicates.isNotEmpty) {
      final saveAnyway = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Possible duplicate food'),
          content: Text(
            'Similar foods already exist:\n'
            '${possibleDuplicates.map((food) => '• ${food.name}').join('\n')}\n\n'
            'Save this food anyway?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save anyway'),
            ),
          ],
        ),
      );
      if (saveAnyway != true || !mounted) {
        if (mounted) setState(() => _saving = false);
        return;
      }
    }

    final nutrition = _nutrition!;
    final description =
        'Estimated from FoodTrack catalog ingredients: '
        '${_ingredients.map((ingredient) => '${ingredient.amount!.toStringAsFixed(ingredient.amount == ingredient.amount!.roundToDouble() ? 0 : 1)} × ${ingredient.food.name} (${ingredient.food.servingLabel})').join(', ')}.';
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _saving = true);
    try {
      final food = await context.read<FoodViewModel>().addCustom(
        name: name,
        category: 'Custom',
        servingLabel: '1 serving',
        description: description,
        calories: nutrition.calories,
        protein: nutrition.protein,
        carbs: nutrition.carbs,
        fat: nutrition.fat,
        fiber: nutrition.fiber,
        sugar: nutrition.sugar,
        sodium: nutrition.sodium,
        imageBytes: _photoBytes,
        imageContentType: _photoContentType ?? 'image/jpeg',
      );
      if (!mounted) return;
      final profile = context.read<ProfileViewModel>().profile;
      context.read<RecommendationViewModel>().addCustomFood(food);
      context.read<RecommendationViewModel>().generate(
        profile,
        context.read<DiaryViewModel>(),
        trigger: 'manual',
      );
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text('$name saved with estimated nutrition per serving.'),
        ),
      );
    } catch (_) {
      _showMessage(
        'Could not save this meal. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final nutrition = _nutrition;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Create a meal from ingredients',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose ingredients from the food catalog. Nutrition is estimated automatically from each item’s serving size.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              maxLength: 150,
              decoration: const InputDecoration(
                labelText: 'Meal name',
                hintText: 'For example, chicken and rice',
              ),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _recipeServings,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'How many servings does the whole recipe make?',
                helperText: 'Nutrition below is calculated per serving.',
              ),
            ),
            const SizedBox(height: 8),
            _FoodPhotoField(
              enabled: !_saving,
              onChanged: (bytes, contentType) => setState(() {
                _photoBytes = bytes;
                _photoContentType = contentType;
              }),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ingredients',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            if (_ingredients.isEmpty)
              Text(
                'Add foods such as rice, chicken, or vegetables. No calorie or protein entry is needed.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            if (_ingredients.any(
              (ingredient) => ingredient.food.hasIncompleteNutrition,
            ))
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'A selected ingredient has incomplete nutrition data, so this recipe cannot be saved with a reliable estimate. Choose an ingredient with complete nutrition.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            ..._ingredients.asMap().entries.map((entry) {
              final index = entry.key;
              final ingredient = entry.value;
              return Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              ingredient.food.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Remove ${ingredient.food.name}',
                            onPressed: () => setState(() {
                              _ingredients.removeAt(index).dispose();
                            }),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      Text(
                        'One catalog serving: ${ingredient.food.servingLabel}',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      TextField(
                        controller: ingredient.amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Amount in catalog servings',
                          hintText: 'For example, 1 or 0.5',
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            OutlinedButton.icon(
              onPressed: _saving ? null : _addIngredient,
              icon: const Icon(Icons.add),
              label: const Text('Add ingredient'),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Estimated nutrition per serving',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    if (nutrition == null)
                      Text(
                        'Add ingredients and valid amounts to calculate nutrition.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      )
                    else
                      Text(
                        '${nutrition.calories.toStringAsFixed(0)} kcal · '
                        'Protein ${nutrition.protein.toStringAsFixed(1)} g · '
                        'Carbs ${nutrition.carbs.toStringAsFixed(1)} g · '
                        'Fat ${nutrition.fat.toStringAsFixed(1)} g · '
                        'Fiber ${nutrition.fiber.toStringAsFixed(1)} g · '
                        'Sugar ${nutrition.sugar.toStringAsFixed(1)} g · '
                        'Sodium ${nutrition.sodium.toStringAsFixed(0)} mg',
                      ),
                    const SizedBox(height: 6),
                    Text(
                      'Estimates use the catalog values and may differ from actual ingredients or cooking methods.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _saveRecipe,
              child: Text(_saving ? 'Saving…' : 'Save meal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecipeIngredientDraft {
  _RecipeIngredientDraft({required this.food, required this.amountController});

  final Food food;
  final TextEditingController amountController;
  double? get amount => double.tryParse(amountController.text.trim());

  void dispose() => amountController.dispose();
}

class _FoodPhotoField extends StatefulWidget {
  const _FoodPhotoField({required this.enabled, required this.onChanged});

  final bool enabled;
  final void Function(Uint8List? bytes, String? contentType) onChanged;

  @override
  State<_FoodPhotoField> createState() => _FoodPhotoFieldState();
}

class _FoodPhotoFieldState extends State<_FoodPhotoField> {
  Uint8List? _bytes;
  String? _contentType;

  Future<void> _pick() async {
    try {
      final photo = await _chooseFoodPhoto();
      if (photo == null || !mounted) return;
      setState(() {
        _bytes = photo.bytes;
        _contentType = photo.contentType;
      });
      widget.onChanged(_bytes, _contentType);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not choose a photo: $error')),
      );
    }
  }

  void _remove() {
    setState(() {
      _bytes = null;
      _contentType = null;
    });
    widget.onChanged(null, null);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          if (_bytes != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.memory(
                _bytes!,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
              ),
            ),
          if (_bytes != null) const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: widget.enabled ? _pick : null,
            icon: const Icon(Icons.add_a_photo_outlined),
            label: Text(
              _bytes == null ? 'Add photo (optional)' : 'Change photo',
            ),
          ),
          if (_bytes != null)
            IconButton(
              tooltip: 'Remove photo',
              onPressed: widget.enabled ? _remove : null,
              icon: const Icon(Icons.close),
            ),
        ],
      ),
      const Text(
        'Food photos are shared publicly with the catalog.',
        style: TextStyle(fontSize: 12),
      ),
    ],
  );
}

class _ManualFoodSheet extends StatefulWidget {
  const _ManualFoodSheet();

  @override
  State<_ManualFoodSheet> createState() => _ManualFoodSheetState();
}

class _ManualFoodSheetState extends State<_ManualFoodSheet> {
  final _name = TextEditingController();
  final _serving = TextEditingController(text: '1 serving');
  final _lookup = TextEditingController();
  final _nutrients = {
    'calories': TextEditingController(),
    'protein': TextEditingController(),
    'carbs': TextEditingController(),
    'fat': TextEditingController(),
    'fiber': TextEditingController(),
    'sugar': TextEditingController(),
    'sodium': TextEditingController(),
  };
  Food? _nutritionSource;
  Uint8List? _photoBytes;
  String? _photoContentType;
  bool _lookupRequested = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _serving.dispose();
    _lookup.dispose();
    for (final controller in _nutrients.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _selectSource(Food food) {
    setState(() {
      _nutritionSource = food;
      _name.text = food.name;
      _serving.text = food.servingLabel;
      for (final entry in _nutrients.entries) {
        final key = entry.key;
        entry.value.text = food.isNutrientAvailable(key)
            ? (key == 'calories'
                  ? food.calories.toStringAsFixed(0)
                  : switch (key) {
                      'protein' => food.protein,
                      'carbs' => food.carbs,
                      'fat' => food.fat,
                      'fiber' => food.fiber,
                      'sugar' => food.sugar,
                      'sodium' => food.sodium,
                      _ => 0,
                    }.toStringAsFixed(key == 'sodium' ? 0 : 1))
            : '';
      }
    });
  }

  double? _value(String key) {
    final text = _nutrients[key]!.text.trim();
    if (text.isEmpty) return null;
    return double.tryParse(text);
  }

  String _nutrientLabel(String key) {
    final name = '${key[0].toUpperCase()}${key.substring(1)}';
    if (key == 'calories') return '$name (kcal, required)';
    final unit = key == 'sodium' ? 'mg' : 'g';
    return '$name ($unit, optional)';
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    final serving = _serving.text.trim();
    if (name.isEmpty || name.length > 150) {
      _showMessage('Enter a food name (up to 150 characters).');
      return;
    }
    if (serving.isEmpty || serving.length > 100) {
      _showMessage('Enter a serving size (up to 100 characters).');
      return;
    }
    for (final entry in _nutrients.entries) {
      final raw = entry.value.text.trim();
      final value = _value(entry.key);
      if ((raw.isNotEmpty && (value == null || !value.isFinite || value < 0)) ||
          (entry.key == 'calories' && value == null)) {
        _showMessage(
          'Enter a valid non-negative ${entry.key} value. Calories are required.',
        );
        return;
      }
    }

    setState(() => _saving = true);
    final canContinue = await _confirmPossibleDuplicate(context, name);
    if (!mounted) return;
    if (!canContinue) {
      setState(() => _saving = false);
      return;
    }
    try {
      final food = await context.read<FoodViewModel>().addCustom(
        name: name,
        category: 'Custom',
        servingLabel: serving,
        description: _nutritionSource == null
            ? 'Nutrition entered by a FoodTrack user; not independently verified.'
            : 'Nutrition copied from ${_nutritionSource!.source == 'openfoodfacts' ? 'Open Food Facts' : 'USDA FoodData Central'}.',
        calories: _value('calories')!,
        protein: _value('protein'),
        carbs: _value('carbs'),
        fat: _value('fat'),
        fiber: _value('fiber'),
        sugar: _value('sugar'),
        sodium: _value('sodium'),
        imageBytes: _photoBytes,
        imageContentType: _photoContentType ?? 'image/jpeg',
        nutritionSource: _nutritionSource,
      );
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            '${food.name} posted to the shared catalog as unverified.',
          ),
        ),
      );
    } catch (error) {
      _showMessage('Could not post this food: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FoodViewModel>();
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Post a food',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Search Open Food Facts or USDA to fill nutrition automatically. '
              'If there is no match, enter known values manually. Posts remain unverified.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _lookup,
              decoration: const InputDecoration(
                labelText: 'Find nutrition online',
                hintText: 'Food name or barcode',
              ),
            ),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: vm.onlineLoading
                      ? null
                      : () {
                          setState(() => _lookupRequested = true);
                          vm.searchOnline('openfoodfacts', query: _lookup.text);
                        },
                  child: const Text('Open Food Facts'),
                ),
                TextButton(
                  onPressed: vm.onlineLoading
                      ? null
                      : () {
                          setState(() => _lookupRequested = true);
                          vm.searchOnline('usda', query: _lookup.text);
                        },
                  child: const Text('USDA'),
                ),
              ],
            ),
            if (_lookupRequested && vm.onlineLoading)
              const Center(child: CircularProgressIndicator()),
            if (_lookupRequested && vm.onlineError != null)
              Text(
                vm.onlineError!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            if (_lookupRequested &&
                vm.onlineSource == 'openfoodfacts' &&
                vm.onlineResults.isNotEmpty)
              const Text(
                'Open Food Facts data is provided under the ODbL.',
                style: TextStyle(fontSize: 12),
              ),
            if (_lookupRequested && vm.onlineResults.isNotEmpty)
              SizedBox(
                height: 180,
                child: ListView.builder(
                  itemCount: vm.onlineResults.length,
                  itemBuilder: (_, index) {
                    final food = vm.onlineResults[index];
                    return ListTile(
                      dense: true,
                      title: Text(food.name),
                      subtitle: Text(
                        '${food.servingLabel} · '
                        '${food.formattedNutrient('calories', decimalPlaces: 0, unit: 'kcal')}',
                      ),
                      onTap: () => _selectSource(food),
                    );
                  },
                ),
              ),
            if (_nutritionSource != null)
              Text(
                'Selected ${_nutritionSource!.source == 'openfoodfacts' ? 'Open Food Facts (ODbL)' : 'USDA FoodData Central'} result.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              controller: _name,
              maxLength: 150,
              decoration: const InputDecoration(labelText: 'Food name'),
            ),
            TextField(
              controller: _serving,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Serving size'),
            ),
            for (final entry in _nutrients.entries)
              TextField(
                controller: entry.value,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: _nutrientLabel(entry.key),
                ),
              ),
            const SizedBox(height: 8),
            _FoodPhotoField(
              enabled: !_saving,
              onChanged: (bytes, contentType) => setState(() {
                _photoBytes = bytes;
                _photoContentType = contentType;
              }),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Posting…' : 'Post food'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> _confirmPossibleDuplicate(
  BuildContext context,
  String name,
) async {
  List<Food> similar;
  try {
    similar = await context.read<FoodViewModel>().findSimilarFoods(name);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not check for similar foods: $error')),
      );
    }
    return false;
  }
  if (!context.mounted) return false;
  if (similar.isEmpty) return true;
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Possible duplicate food'),
          content: Text(
            'Similar foods already exist:\n'
            '${similar.map((food) => '• ${food.name}').join('\n')}\n\n'
            'Post this food anyway?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Post anyway'),
            ),
          ],
        ),
      ) ??
      false;
}

Future<({Uint8List bytes, String contentType})?> _chooseFoodPhoto() async {
  final photo = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1200,
    maxHeight: 1200,
    imageQuality: 80,
  );
  if (photo == null) return null;
  return (
    bytes: await photo.readAsBytes(),
    contentType: photo.mimeType ?? 'image/jpeg',
  );
}
