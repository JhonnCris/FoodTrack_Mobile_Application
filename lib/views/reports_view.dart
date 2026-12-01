import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../models/daily_nutrition.dart';
import '../viewmodels/diary_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import 'widgets/common_widgets.dart';

class ReportsView extends StatelessWidget {
  const ReportsView({super.key});

  @override
  Widget build(BuildContext context) {
    final diary = context.watch<DiaryViewModel>();
    final profile = context.watch<ProfileViewModel>().profile;
    final data = diary.reportNutrition;
    return Scaffold(
      appBar: AppBar(title: const Text('Nutrition report')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<ReportRange>(
                segments: ReportRange.values
                    .map(
                      (range) =>
                          ButtonSegment(value: range, label: Text(range.label)),
                    )
                    .toList(),
                selected: {diary.reportRange},
                onSelectionChanged: (ranges) => context
                    .read<DiaryViewModel>()
                    .selectReportRange(ranges.first),
              ),
              const SizedBox(height: 16),
              if (diary.reportLoading)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (diary.reportError != null)
                _ReportMessage(
                  icon: Icons.cloud_off_outlined,
                  message: diary.reportError!,
                  action: () => context.read<DiaryViewModel>().loadReport(),
                  actionLabel: 'Retry',
                )
              else if (data.isEmpty)
                const _ReportMessage(
                  icon: Icons.bar_chart_outlined,
                  message: 'No report data is available for this range.',
                )
              else
                _ReportContent(
                  data: data,
                  target: profile.calorieTarget,
                  proteinTarget: profile.proteinTarget,
                  carbsTarget: profile.carbsTarget,
                  fatTarget: profile.fatTarget,
                  foodFrequencies: diary.foodFrequencies,
                  foodFrequenciesLoading: diary.foodFrequenciesLoading,
                  foodFrequenciesError: diary.foodFrequenciesError,
                  onRetryFoodFrequencies: context
                      .read<DiaryViewModel>()
                      .loadFoodFrequencies,
                ),
              const SizedBox(height: 12),
              Text(
                'Totals are calculated from saved meal nutrition snapshots. Empty dates are shown as zero; macro totals may be incomplete when food nutrition values are unavailable.',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportContent extends StatelessWidget {
  const _ReportContent({
    required this.data,
    required this.target,
    required this.proteinTarget,
    required this.carbsTarget,
    required this.fatTarget,
    required this.foodFrequencies,
    required this.foodFrequenciesLoading,
    required this.foodFrequenciesError,
    required this.onRetryFoodFrequencies,
  });
  final List<DailyNutrition> data;
  final double target;
  final double proteinTarget;
  final double carbsTarget;
  final double fatTarget;
  final List<FoodFrequency> foodFrequencies;
  final bool foodFrequenciesLoading;
  final String? foodFrequenciesError;
  final VoidCallback onRetryFoodFrequencies;

  @override
  Widget build(BuildContext context) {
    final colors = NutritionColors.of(context);
    final useDailyList = MediaQuery.textScalerOf(context).scale(16) > 18;
    final totalCalories = data.fold(0.0, (sum, day) => sum + day.calories);
    final average = totalCalories / data.length;
    final targetHits = data
        .where((day) => (day.calories - target).abs() <= target * .1)
        .length;
    final maxValue = [
      ...data.map((day) => day.calories),
      target,
    ].reduce((left, right) => left > right ? left : right);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _tile(
                'Average / day',
                '${average.toStringAsFixed(0)} kcal',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _tile('On target', '$targetHits of ${data.length} days'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        NutrientTargetNotice(
          periodLabel: 'Average daily intake',
          calories:
              data.fold(0.0, (sum, day) => sum + day.calories) / data.length,
          calorieTarget: target,
          protein:
              data.fold(0.0, (sum, day) => sum + day.protein) / data.length,
          proteinTarget: proteinTarget,
          carbs: data.fold(0.0, (sum, day) => sum + day.carbs) / data.length,
          carbsTarget: carbsTarget,
          fat: data.fold(0.0, (sum, day) => sum + day.fat) / data.length,
          fatTarget: fatTarget,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Average daily goal completion',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  'Average intake as a percentage of your current daily targets.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                _completion('Calories', target, colors.positive),
                _completion('Protein', proteinTarget, colors.protein),
                _completion('Carbohydrates', carbsTarget, colors.carbs),
                _completion('Fat', fatTarget, colors.fat),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Frequently logged foods',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  'By number of meal entries in this report range.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                if (foodFrequenciesLoading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(),
                    ),
                  )
                else if (foodFrequenciesError != null)
                  Row(
                    children: [
                      Expanded(child: Text(foodFrequenciesError!)),
                      TextButton(
                        onPressed: onRetryFoodFrequencies,
                        child: const Text('Retry'),
                      ),
                    ],
                  )
                else if (foodFrequencies.isEmpty)
                  const Text('No foods were logged in this range.')
                else
                  for (final item in foodFrequencies)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: Text(item.foodName),
                      trailing: Text(
                        '${item.logCount} ${item.logCount == 1 ? 'log' : 'logs'}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: _tile('Avg protein', _average((day) => day.protein)),
            ),
            const SizedBox(width: 8),
            Expanded(child: _tile('Avg carbs', _average((day) => day.carbs))),
            const SizedBox(width: 8),
            Expanded(child: _tile('Avg fat', _average((day) => day.fat))),
          ],
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Calories',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text('Daily target: ${target.toStringAsFixed(0)} kcal'),
                if (!useDailyList) ...[
                  const SizedBox(height: 8),
                  const Text('! marks days more than 10% above target.'),
                  const SizedBox(height: 12),
                  ExcludeSemantics(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (final day in data) _bar(day, maxValue, colors),
                        ],
                      ),
                    ),
                  ),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Daily calorie details'),
                    children: [
                      for (final day in data) _dayDetails(context, day),
                    ],
                  ),
                ] else ...[
                  const SizedBox(height: 8),
                  for (final day in data) _dayDetails(context, day),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  bool _isAboveTarget(DailyNutrition day) => day.calories > target * 1.1;

  Widget _dayDetails(BuildContext context, DailyNutrition day) {
    final date = MaterialLocalizations.of(context).formatMediumDate(day.day);
    final calories = '${day.calories.toStringAsFixed(0)} kcal';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(date),
      subtitle: Text(
        _isAboveTarget(day)
            ? '$calories · More than 10% above target'
            : calories,
      ),
    );
  }

  Widget _bar(DailyNutrition day, double maxValue, NutritionColors colors) {
    final height = maxValue == 0
        ? 4.0
        : (day.calories / maxValue * 126).clamp(4.0, 126.0);
    final over = _isAboveTarget(day);
    return SizedBox(
      width: 56,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${day.calories.toStringAsFixed(0)}${over ? ' !' : ''}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 4),
          Container(
            height: height,
            width: 24,
            decoration: BoxDecoration(
              color: over ? colors.warning : colors.positive,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            DateFormat.Md().format(day.day),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ),
    );
  }

  String _average(double Function(DailyNutrition) value) =>
      '${(data.fold(0.0, (sum, day) => sum + value(day)) / data.length).toStringAsFixed(0)} g';

  Widget _completion(String label, double target, Color color) {
    final actual = switch (label) {
      'Calories' => data.fold(0.0, (sum, day) => sum + day.calories),
      'Protein' => data.fold(0.0, (sum, day) => sum + day.protein),
      'Carbohydrates' => data.fold(0.0, (sum, day) => sum + day.carbs),
      _ => data.fold(0.0, (sum, day) => sum + day.fat),
    };
    final percent = target <= 0 ? 0.0 : actual / data.length / target * 100;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(label)),
              Text('${percent.toStringAsFixed(0)}%'),
            ],
          ),
          const SizedBox(height: 4),
          LinearProgressIndicator(
            value: (percent / 100).clamp(0.0, 1.0),
            color: color,
          ),
        ],
      ),
    );
  }

  Widget _tile(String label, String value) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    ),
  );
}

class _ReportMessage extends StatelessWidget {
  const _ReportMessage({
    required this.icon,
    required this.message,
    this.action,
    this.actionLabel,
  });
  final IconData icon;
  final String message;
  final VoidCallback? action;
  final String? actionLabel;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Icon(icon, size: 36),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center),
          if (action != null)
            TextButton(onPressed: action, child: Text(actionLabel!)),
        ],
      ),
    ),
  );
}
