import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/user_profile.dart';
import '../viewmodels/onboarding_viewmodel.dart';
import '../viewmodels/profile_viewmodel.dart';
import '../viewmodels/recommendation_viewmodel.dart';
import '../viewmodels/diary_viewmodel.dart';
import 'widgets/goal_icon.dart';

/// The profile setup flow shown after authentication.
class OnboardingView extends StatelessWidget {
  const OnboardingView({super.key});

  @override
  Widget build(BuildContext context) {
    final ob = context.watch<OnboardingViewModel>();
    final profileVm = context.read<ProfileViewModel>();

    final steps = <Widget>[
      const _AccountStep(),
      const _BodyStep(),
      const _GoalStep(),
      const _ActivityStep(),
      const _DietStep(),
      const _PreferencesStep(),
      const _ReviewStep(),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: ob.isFirst
            ? const Icon(Icons.restaurant_rounded)
            : IconButton(
                tooltip: 'Previous step',
                icon: const Icon(Icons.arrow_back),
                onPressed: ob.back,
              ),
        title: Text(
          'Step ${ob.step + 1} of ${OnboardingViewModel.totalSteps}',
          style: const TextStyle(fontSize: 16),
        ),
      ),
      body: Column(
        children: [
          LinearProgressIndicator(value: ob.progress, minHeight: 4),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: SingleChildScrollView(
                  key: ValueKey(ob.step),
                  padding: const EdgeInsets.all(20),
                  child: steps[ob.step],
                ),
              ),
            ),
          ),
          SafeArea(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: [
                    if (!ob.isFirst) ...[
                      OutlinedButton(
                        onPressed: ob.back,
                        child: const Text('Back'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          if (ob.isLast) {
                            profileVm.completeOnboarding();
                            context.read<RecommendationViewModel>().generate(
                              profileVm.profile,
                              context.read<DiaryViewModel>(),
                              trigger: 'onboarding',
                            );
                          } else {
                            ob.next();
                          }
                        },
                        child: Text(
                          ob.isLast ? 'Generate my recommendations' : 'Next',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Widget _title(BuildContext context, String t, String sub) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(t, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
    const SizedBox(height: 6),
    Text(
      sub,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
    const SizedBox(height: 24),
  ],
);

class _AccountStep extends StatelessWidget {
  const _AccountStep();

  @override
  Widget build(BuildContext context) {
    final vm = context.read<ProfileViewModel>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(
          context,
          'Welcome to FoodTrack',
          'Tell us what to call you so we can personalize your food ideas.',
        ),
        TextFormField(
          initialValue: vm.profile.name == 'Guest' ? '' : vm.profile.name,
          onChanged: (v) =>
              vm.profile.name = v.trim().isEmpty ? 'Guest' : v.trim(),
          decoration: const InputDecoration(labelText: 'Name'),
        ),
      ],
    );
  }
}

class _BodyStep extends StatelessWidget {
  const _BodyStep();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final p = vm.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(
          context,
          'Your starting point',
          'Used only to estimate your daily targets. You can change this anytime.',
        ),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<ProfileSex>(
            style: const ButtonStyle(
              padding: WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 5, vertical: 10),
              ),
              visualDensity: VisualDensity.compact,
            ),
            segments: ProfileSex.values
                .map(
                  (sex) => ButtonSegment(
                    value: sex,
                    label: Text(
                      sex.label,
                      softWrap: false,
                      overflow: TextOverflow.clip,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                )
                .toList(),
            selected: {p.sex},
            onSelectionChanged: (s) => vm.update((x) => x.sex = s.first),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Body measurements',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'Enter your exact details. You can update these later.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 12),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Date of birth'),
          subtitle: Text(
            '${p.birthDate.year}-${p.birthDate.month.toString().padLeft(2, '0')}-${p.birthDate.day.toString().padLeft(2, '0')} (${p.age} years old)',
          ),
          trailing: const Icon(Icons.calendar_month_outlined),
          onTap: () async {
            final selected = await showDatePicker(
              context: context,
              initialDate: p.birthDate,
              firstDate: DateTime(DateTime.now().year - 120),
              lastDate: DateTime(DateTime.now().year - 12),
            );
            if (selected != null) {
              vm.update((profile) => profile.birthDate = selected);
            }
          },
        ),
        const SizedBox(height: 12),
        _numberField(
          label: 'Height',
          initialValue: p.heightCm.toStringAsFixed(0),
          suffix: 'cm',
          decimal: true,
          onChanged: (value) {
            final height = double.tryParse(value);
            if (height != null && height >= 80 && height <= 250) {
              vm.update((profile) => profile.heightCm = height);
            }
          },
        ),
        const SizedBox(height: 12),
        _numberField(
          label: 'Weight',
          initialValue: p.weightKg.toStringAsFixed(1),
          suffix: 'kg',
          decimal: true,
          onChanged: (value) {
            final weight = double.tryParse(value);
            if (weight != null && weight >= 20 && weight <= 400) {
              vm.update((profile) => profile.weightKg = weight);
            }
          },
        ),
      ],
    );
  }

  Widget _numberField({
    required String label,
    required String initialValue,
    required String suffix,
    required ValueChanged<String> onChanged,
    bool decimal = false,
  }) => TextFormField(
    initialValue: initialValue,
    onChanged: onChanged,
    keyboardType: TextInputType.numberWithOptions(decimal: decimal),
    inputFormatters: [
      FilteringTextInputFormatter.allow(
        decimal ? RegExp(r'^\d*\.?\d{0,1}') : RegExp(r'^\d*'),
      ),
    ],
    decoration: InputDecoration(
      labelText: label,
      suffixText: suffix,
      helperText: decimal ? 'Use decimals if needed' : null,
    ),
  );
}

class _GoalStep extends StatelessWidget {
  const _GoalStep();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final p = vm.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(
          context,
          'What’s your main goal?',
          'Pick the one that matters most right now.',
        ),
        ...FitnessGoal.values.map(
          (g) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              color: p.goal == g
                  ? Theme.of(context).colorScheme.primaryContainer
                  : null,
              child: ListTile(
                minVerticalPadding: 14,
                leading: GoalIcon(g),
                title: Text(
                  g.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                selected: p.goal == g,
                trailing: Icon(
                  p.goal == g
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                onTap: () => vm.update((x) => x.goal = g),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActivityStep extends StatelessWidget {
  const _ActivityStep();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(
          context,
          'How active are you?',
          'Choose what best matches a typical week.',
        ),
        for (final activity in ActivityLevel.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              color: vm.profile.activity == activity
                  ? colors.primaryContainer
                  : null,
              child: ListTile(
                title: Text(activity.label),
                subtitle: Text(switch (activity) {
                  ActivityLevel.sedentary =>
                    'Mostly seated with little exercise',
                  ActivityLevel.light => 'Light exercise 1–3 days a week',
                  ActivityLevel.moderate => 'Exercise 3–5 days a week',
                  ActivityLevel.active => 'Hard exercise 6–7 days a week',
                }),
                selected: vm.profile.activity == activity,
                trailing: Icon(
                  vm.profile.activity == activity
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                ),
                onTap: () =>
                    vm.update((profile) => profile.activity = activity),
              ),
            ),
          ),
      ],
    );
  }
}

class _DietStep extends StatelessWidget {
  const _DietStep();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final p = vm.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(
          context,
          'Make it work for you',
          'We\'ll leave out foods that conflict with these.',
        ),
        const Text('Diet', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: DietPreference.values
              .map(
                (d) => ChoiceChip(
                  label: Text(d.label),
                  selected: p.diet == d,
                  onSelected: (_) => vm.update((x) => x.diet = d),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 20),
        const Text(
          'Allergies (optional)',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: UserProfile.canonicalAllergenCodes
              .map(
                (a) => FilterChip(
                  label: Text(a),
                  selected: p.allergies.contains(a),
                  onSelected: (_) => vm.toggleAllergy(a),
                ),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _PreferencesStep extends StatefulWidget {
  const _PreferencesStep();

  @override
  State<_PreferencesStep> createState() => _PreferencesStepState();
}

class _PreferencesStepState extends State<_PreferencesStep> {
  final _dislikeController = TextEditingController();

  @override
  void dispose() {
    _dislikeController.dispose();
    super.dispose();
  }

  void _addDislike(ProfileViewModel vm, String value) {
    final dislike = value.trim();
    if (dislike.isEmpty) return;
    vm.update((profile) => profile.dislikedFoods.add(dislike));
    _dislikeController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<ProfileViewModel>();
    final p = vm.profile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _title(
          context,
          'Fine-tune your plan',
          'Tell us which foods to leave out of your recommendations.',
        ),
        const Text(
          'Foods you dislike (optional)',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          'We will leave matching foods out of your recommendations.',
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 13,
          ),
        ),
        if (p.dislikedFoods.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: p.dislikedFoods
                .map(
                  (food) => InputChip(
                    label: Text(food),
                    onDeleted: () => vm.update(
                      (profile) => profile.dislikedFoods.remove(food),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: _dislikeController,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (value) => _addDislike(vm, value),
          decoration: InputDecoration(
            labelText: 'Add a food to avoid',
            suffixIcon: IconButton(
              tooltip: 'Add disliked food',
              onPressed: () => _addDislike(vm, _dislikeController.text),
              icon: const Icon(Icons.add),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReviewStep extends StatelessWidget {
  const _ReviewStep();

  @override
  Widget build(BuildContext context) {
    final p = context.watch<ProfileViewModel>().profile;
    Widget row(String l, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l),
          Flexible(
            child: Text(
              v,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(
          context,
          'Review your plan',
          'You can go back to change anything.',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                row('Name', p.name),
                row(
                  'Age / height / weight',
                  '${p.age} · ${p.heightCm.round()} cm · ${p.weightKg.round()} kg',
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: GoalIcon(p.goal),
                  title: const Text('Goal'),
                  subtitle: Text(p.goal.label),
                ),
                row('Activity', p.activity.label),
                row('Diet', p.diet.label),
                row(
                  'Allergies',
                  p.allergies.isEmpty ? 'None' : p.allergies.join(', '),
                ),
                row(
                  'Foods to avoid',
                  p.dislikedFoods.isEmpty ? 'None' : p.dislikedFoods.join(', '),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: ListTile(
            leading: GoalIcon(p.goal),
            title: Text('${p.calorieTarget.round()} kcal daily target'),
            subtitle: Text(
              '${p.proteinTarget.round()} g protein · ${p.carbsTarget.round()} g carbs · ${p.fatTarget.round()} g fat',
            ),
          ),
        ),
      ],
    );
  }
}
