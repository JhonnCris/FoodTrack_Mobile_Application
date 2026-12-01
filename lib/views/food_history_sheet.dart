import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/meal_entry.dart';
import '../viewmodels/food_history_viewmodel.dart';

enum _FoodHistorySection { logged, liked }

Future<void> showFoodHistorySheet(
  BuildContext context, {
  bool showFavorites = false,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => SafeArea(
    child: FractionallySizedBox(
      heightFactor: 0.82,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              'Food history',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(child: FoodHistoryPane(showFavorites: showFavorites)),
        ],
      ),
    ),
  ),
);

class FoodHistoryPane extends StatefulWidget {
  const FoodHistoryPane({super.key, this.showFavorites = false});

  final bool showFavorites;

  @override
  State<FoodHistoryPane> createState() => _FoodHistoryPaneState();
}

class _FoodHistoryPaneState extends State<FoodHistoryPane> {
  late var _section = widget.showFavorites
      ? _FoodHistorySection.liked
      : _FoodHistorySection.logged;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(context.read<FoodHistoryViewModel>().load());
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final history = context.watch<FoodHistoryViewModel>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<_FoodHistorySection>(
            segments: const [
              ButtonSegment(
                value: _FoodHistorySection.logged,
                label: Text('Logged foods'),
              ),
              ButtonSegment(
                value: _FoodHistorySection.liked,
                label: Text('Liked / favorites'),
              ),
            ],
            selected: {_section},
            onSelectionChanged: (sections) =>
                setState(() => _section = sections.first),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: history.loading
                ? const Center(child: CircularProgressIndicator())
                : history.error != null && history.loggedFoods.isEmpty
                ? _HistoryError(
                    message: history.error!,
                    onRetry: () => unawaited(history.load()),
                  )
                : _section == _FoodHistorySection.logged
                ? _loggedFoods(history)
                : _likedFoods(history),
          ),
        ],
      ),
    );
  }

  Widget _loggedFoods(FoodHistoryViewModel history) {
    if (history.loggedFoods.isEmpty) {
      return const Center(child: Text('No logged foods yet.'));
    }
    final hasFooter = history.hasMore || history.error != null;
    return ListView.separated(
      itemCount: history.loggedFoods.length + (hasFooter ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        if (index == history.loggedFoods.length) {
          if (history.error != null) {
            return _HistoryError(
              message: history.error!,
              onRetry: history.loadingMore
                  ? null
                  : () => unawaited(history.loadMore()),
            );
          }
          return Center(
            child: TextButton(
              onPressed: history.loadingMore
                  ? null
                  : () => unawaited(history.loadMore()),
              child: history.loadingMore
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Load more'),
            ),
          );
        }
        return _LoggedFoodTile(entry: history.loggedFoods[index]);
      },
    );
  }

  Widget _likedFoods(FoodHistoryViewModel history) {
    if (history.likedFoods.isEmpty) {
      return const Center(child: Text('No liked foods yet.'));
    }
    return ListView.separated(
      itemCount: history.likedFoods.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, index) {
        final food = history.likedFoods[index];
        return Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.restaurant_rounded)),
            title: Text(food.name),
            subtitle: Text(
              '${food.servingLabel} · '
              '${food.formattedNutrient('calories', decimalPlaces: 0, unit: 'kcal')}',
            ),
          ),
        );
      },
    );
  }
}

class _LoggedFoodTile extends StatelessWidget {
  const _LoggedFoodTile({required this.entry});

  final MealEntry entry;

  @override
  Widget build(BuildContext context) {
    final loggedAt = DateFormat('EEE, MMM d, y · h:mm a')
        .format(entry.date.toLocal());
    return Card(
      child: ListTile(
        leading: const CircleAvatar(child: Icon(Icons.restaurant_rounded)),
        title: Text(entry.food.name),
        subtitle: Text(
          '${entry.type.label} · ${entry.servings.toStringAsFixed(1)} servings\n'
          '$loggedAt',
        ),
        isThreeLine: true,
        trailing: Text(
          '${entry.calories.toStringAsFixed(0)} kcal',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _HistoryError extends StatelessWidget {
  const _HistoryError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(message, textAlign: TextAlign.center),
        if (onRetry != null)
          TextButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}
