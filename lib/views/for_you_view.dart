import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/user_profile.dart';
import '../viewmodels/profile_viewmodel.dart';
import '../viewmodels/diary_viewmodel.dart';
import '../viewmodels/recommendation_viewmodel.dart';
import 'food_view.dart';
import 'widgets/common_widgets.dart';
import 'widgets/goal_icon.dart';

class ForYouView extends StatelessWidget {
  const ForYouView({super.key});

  @override
  Widget build(BuildContext context) {
    final recVm = context.watch<RecommendationViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('For You'),
        actions: [
          IconButton(
            tooltip: 'Regenerate',
            icon: const Icon(Icons.refresh),
            onPressed: () => recVm.generate(
              profile,
              context.read<DiaryViewModel>(),
              trigger: 'manual',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  GoalIcon(profile.goal),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Goal: ${profile.goal.label}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          profile.diet.label +
                              (profile.allergies.isEmpty
                                  ? ''
                                  : ' · avoiding ${profile.allergies.join(', ')}'),
                          style: TextStyle(
                            fontSize: 12,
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
          const SizedBox(height: 12),
          if (recVm.items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(
                child: Text('No matches. Try loosening your filters.'),
              ),
            ),
          ...recVm.items.map((r) {
            final sourceLabel = switch (r.food.source) {
              'usda' => 'USDA FoodData Central',
              'openfoodfacts' => 'Open Food Facts (ODbL)',
              _ => null,
            };
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          height: 152,
                          child: FoodImage(food: r.food),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        r.food.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${r.food.servingLabel} · ${r.food.formattedNutrient('calories', decimalPlaces: 0, unit: 'kcal')}',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                      if (sourceLabel != null)
                        Text(
                          sourceLabel,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (r.food.indicators.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: r.food.indicators
                              .map(IndicatorChip.new)
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 12),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.auto_awesome_outlined,
                                size: 18,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text('Why this food? ${r.reason}'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FoodDetailView(food: r.food),
                              ),
                            ),
                            child: const Text('View details'),
                          ),
                          FilledButton.icon(
                            onPressed: () => showAddToLogSheet(context, r.food),
                            icon: const Icon(Icons.add),
                            label: const Text('Add to log'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          Text(
            'For general nutrition information only; not medical advice. Allergen '
            'filtering depends on available data and cannot guarantee a food is '
            'allergen-free. Check labels and consult a qualified professional when needed.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
