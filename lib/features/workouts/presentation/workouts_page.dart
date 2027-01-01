import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../app/responsive.dart';
import '../../../app/unit_converter.dart';
import '../../../core/config/supabase_config.dart';
import '../../profile/presentation/profile_providers.dart';
import '../data/workout_repository.dart';

final workoutRepositoryProvider = Provider<WorkoutRepository?>((ref) {
  final client = SupabaseConfig.client;
  return client == null ? null : WorkoutRepository(client);
});

final workoutPlansProvider = FutureProvider<List<Map<String, dynamic>>>((
  ref,
) async {
  final repo = ref.watch(workoutRepositoryProvider);
  if (repo == null) throw StateError('Supabase is not configured.');
  var plans = await repo.getPlans();
  if (plans.isEmpty) {
    await repo.ensureStarterPlan();
    plans = await repo.getPlans();
  }
  return plans;
});

final recentWorkoutSessionsProvider =
    FutureProvider<List<Map<String, dynamic>>>((ref) async {
      final repo = ref.watch(workoutRepositoryProvider);
      if (repo == null) return const [];
      return repo.getRecentSessions();
    });

class WorkoutsPage extends ConsumerWidget {
  const WorkoutsPage({super.key});

  Future<void> _createOrEditPlan(
    BuildContext context,
    WidgetRef ref, {
    Map<String, dynamic>? existing,
  }) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final result = await showDialog<_PlanFormResult>(
      context: context,
      builder: (_) => _PlanDialog(existing: existing),
    );
    if (result == null) return;

    try {
      if (existing == null) {
        await repo.createPlan(
          name: result.name,
          description: result.description,
          goal: result.goal,
          daysPerWeek: result.daysPerWeek,
        );
      } else {
        await repo.updatePlan(
          planId: existing['id'] as String,
          name: result.name,
          description: result.description,
          goal: result.goal,
          daysPerWeek: result.daysPerWeek,
        );
      }
      ref.invalidate(workoutPlansProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save plan: $error')));
      }
    }
  }

  Future<void> _deletePlan(
    BuildContext context,
    WidgetRef ref,
    String planId,
    String name,
  ) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete workout plan?'),
        content: Text('Delete "$name" and its scheduled days?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await repo.deletePlan(planId);
      ref.invalidate(workoutPlansProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete plan: $error')),
        );
      }
    }
  }

  Future<void> _deleteSession(
    BuildContext context,
    WidgetRef ref,
    String sessionId,
  ) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.deleteSession(sessionId);
      ref.invalidate(recentWorkoutSessionsProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete session: $error')),
        );
      }
    }
  }

  Future<void> _startQuickWorkout(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    try {
      final sessionId = await repo.startSession();
      if (!context.mounted) return;
      final strings = AppStrings.of(context);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutSessionPage(
            sessionId: sessionId,
            dayTitle: strings.quickWorkout,
            exercises: const [],
          ),
        ),
      );
      ref.invalidate(recentWorkoutSessionsProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start workout: $error')),
        );
      }
    }
  }

  Future<void> _launchSmartGenerator(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final strings = AppStrings.of(context);
    final config =
        await showDialog<({String focus, String equipment, int count})>(
          context: context,
          builder: (_) => _SmartGeneratorDialog(strings: strings),
        );
    if (config == null) return;
    try {
      final catalog = await repo.getExerciseCatalog();
      final exercises = SmartWorkoutGenerator.generateSessionExercises(
        catalog: catalog,
        focus: config.focus,
        equipmentFilter: config.equipment,
        maxExercises: config.count,
      );
      if (exercises.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                strings.isArabic
                    ? 'لا توجد تمارين مطابقة للفلتر المختار.'
                    : 'No exercises matched your filter.',
              ),
            ),
          );
        }
        return;
      }
      final sessionId = await repo.startSession();
      if (!context.mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WorkoutSessionPage(
            sessionId: sessionId,
            dayTitle: strings.smartWorkoutGenerator,
            exercises: exercises,
          ),
        ),
      );
      ref.invalidate(recentWorkoutSessionsProvider);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not generate workout: $error')),
        );
      }
    }
  }

  Future<void> _createCustomExercise(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final strings = AppStrings.of(context);
    final result =
        await showDialog<
          ({String name, String muscle, String equipment, String instructions})
        >(
          context: context,
          builder: (_) => _CreateCustomExerciseDialog(strings: strings),
        );
    if (result == null) return;
    try {
      await repo.createCustomExercise(
        name: result.name,
        muscleGroup: result.muscle,
        equipment: result.equipment,
        instructions: result.instructions,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              strings.isArabic
                  ? 'تم حفظ التمرين المخصص في مكتبتك.'
                  : 'Custom exercise added to your catalog.',
            ),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create exercise: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plans = ref.watch(workoutPlansProvider);
    final recentSessions = ref.watch(recentWorkoutSessionsProvider);
    final strings = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(strings.workoutsTitle)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _createOrEditPlan(context, ref),
        icon: const Icon(Icons.add),
        label: Text(strings.newPlan),
      ),
      body: plans.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: FilledButton(
            onPressed: () => ref.invalidate(workoutPlansProvider),
            child: Text(strings.retry),
          ),
        ),
        data: (items) => RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(workoutPlansProvider);
            ref.invalidate(recentWorkoutSessionsProvider);
            await ref.read(workoutPlansProvider.future);
          },
          child: FitForgePage(
            child: ListView(
              shrinkWrap: true,
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => _startQuickWorkout(context, ref),
                      icon: const Icon(Icons.bolt_rounded),
                      label: Text(strings.quickWorkout),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _launchSmartGenerator(context, ref),
                      icon: const Icon(Icons.auto_awesome_rounded),
                      label: Text(strings.smartWorkoutGenerator),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _createCustomExercise(context, ref),
                      icon: const Icon(Icons.add_circle_outline),
                      label: Text(strings.createCustomExercise),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                FitForgeSectionTitle(
                  title: strings.yourTrainingPlans,
                  subtitle: strings.stayConsistentPlan,
                ),
                const SizedBox(height: 18),
                ...items.map(
                  (plan) => Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFF2C3B18),
                        child: Icon(Icons.fitness_center_rounded),
                      ),
                      title: Text(
                        '${plan['name']}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        '${plan['days_per_week'] ?? 0} days/week • ${plan['description'] ?? ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PopupMenuButton<String>(
                            tooltip: 'Plan actions',
                            onSelected: (action) {
                              if (action == 'edit') {
                                _createOrEditPlan(context, ref, existing: plan);
                              } else if (action == 'delete') {
                                _deletePlan(
                                  context,
                                  ref,
                                  plan['id'] as String,
                                  '${plan['name']}',
                                );
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                          const Icon(Icons.arrow_forward_rounded),
                        ],
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkoutPlanPage(
                            planId: plan['id'] as String,
                            planName: plan['name'] as String,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const FitForgeSectionTitle(
                  title: 'Recent sessions',
                  subtitle: 'Your latest training logs.',
                ),
                const SizedBox(height: 12),
                recentSessions.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (sessions) {
                    if (sessions.isEmpty) {
                      return const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('No workout sessions recorded yet.'),
                        ),
                      );
                    }
                    return Column(
                      children: sessions.map((session) {
                        final plan = session['workout_plans'];
                        final planName = plan is Map<String, dynamic>
                            ? plan['name'] as String?
                            : null;
                        final completed = session['completed_at'] != null;
                        final date = DateTime.tryParse(
                          '${session['started_at']}',
                        )?.toLocal();
                        final dateLabel = date == null
                            ? ''
                            : '${date.day}/${date.month}/${date.year}';
                        return Card(
                          margin: const EdgeInsets.only(bottom: 10),
                          child: ListTile(
                            leading: Icon(
                              completed
                                  ? Icons.check_circle_outline
                                  : Icons.timelapse_rounded,
                              color: completed
                                  ? FitForgeColors.mint
                                  : FitForgeColors.lime,
                            ),
                            title: Text(planName ?? 'Workout session'),
                            subtitle: Text(
                              '$dateLabel • ${completed ? 'Completed' : 'In progress'}',
                            ),
                            trailing: IconButton(
                              tooltip: 'Delete session',
                              onPressed: () => _deleteSession(
                                context,
                                ref,
                                session['id'] as String,
                              ),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 72),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class WorkoutPlanPage extends ConsumerStatefulWidget {
  const WorkoutPlanPage({
    super.key,
    required this.planId,
    required this.planName,
  });
  final String planId;
  final String planName;

  @override
  ConsumerState<WorkoutPlanPage> createState() => _WorkoutPlanPageState();
}

class _WorkoutPlanPageState extends ConsumerState<WorkoutPlanPage> {
  late Future<List<Map<String, dynamic>>> _daysFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final repo = ref.read(workoutRepositoryProvider);
    _daysFuture = repo == null
        ? Future.value(const [])
        : repo.getPlanDays(widget.planId);
  }

  void _refresh() => setState(_load);

  Future<void> _addDay(List<Map<String, dynamic>> currentDays) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final usedNumbers = currentDays
        .map((d) => (d['day_number'] as num?)?.toInt())
        .whereType<int>()
        .toSet();
    final nextDay = List.generate(
      7,
      (i) => i + 1,
    ).firstWhere((n) => !usedNumbers.contains(n), orElse: () => 1);

    final result = await showDialog<_DayFormResult>(
      context: context,
      builder: (_) => _DayDialog(initialDayNumber: nextDay),
    );
    if (result == null) return;
    try {
      await repo.addPlanDay(
        planId: widget.planId,
        dayNumber: result.dayNumber,
        title: result.title,
        notes: result.notes,
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not add day: $error')));
      }
    }
  }

  Future<void> _deleteDay(String dayId) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.deletePlanDay(dayId);
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not delete day: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.planName)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _daysFuture,
        builder: (_, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: FilledButton(
                onPressed: _refresh,
                child: const Text('Retry'),
              ),
            );
          }
          final days = snapshot.data ?? const [];
          return FitForgePage(
            child: ListView(
              shrinkWrap: true,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: FitForgeSectionTitle(
                        title: 'Plan schedule',
                        subtitle: 'Choose a session or add a training day.',
                      ),
                    ),
                    FilledButton.icon(
                      onPressed: days.length >= 7 ? null : () => _addDay(days),
                      icon: const Icon(Icons.add),
                      label: const Text('Add day'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                if (days.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No training days yet. Add a day to start building this plan.',
                      ),
                    ),
                  )
                else
                  ...days.map(
                    (day) => Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 8,
                        ),
                        leading: CircleAvatar(
                          child: Text('${day['day_number']}'),
                        ),
                        title: Text(
                          '${day['title']}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text('${day['notes'] ?? ''}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Delete day',
                              onPressed: () => _deleteDay(day['id'] as String),
                              icon: const Icon(Icons.delete_outline),
                            ),
                            const Icon(Icons.arrow_forward_rounded),
                          ],
                        ),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => WorkoutDayPage(
                              dayId: day['id'] as String,
                              dayTitle: day['title'] as String,
                              planId: widget.planId,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class WorkoutDayPage extends ConsumerStatefulWidget {
  const WorkoutDayPage({
    super.key,
    required this.dayId,
    required this.dayTitle,
    required this.planId,
  });
  final String dayId;
  final String dayTitle;
  final String planId;

  @override
  ConsumerState<WorkoutDayPage> createState() => _WorkoutDayPageState();
}

class _WorkoutDayPageState extends ConsumerState<WorkoutDayPage> {
  late Future<List<Map<String, dynamic>>> _exercisesFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    final repo = ref.read(workoutRepositoryProvider);
    _exercisesFuture = repo == null
        ? Future.value(const [])
        : repo.getDayExercises(widget.dayId);
  }

  void _refresh() => setState(_load);

  Future<void> _addExercise(List<Map<String, dynamic>> existing) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    try {
      final catalog = await repo.getExerciseCatalog();
      if (!mounted) return;
      final nextOrder = existing.isEmpty
          ? 1
          : existing
                    .map((e) => (e['sort_order'] as num?)?.toInt() ?? 0)
                    .reduce((a, b) => a > b ? a : b) +
                1;

      final result = await showDialog<_DayExerciseFormResult>(
        context: context,
        builder: (_) => _AddExerciseDialog(catalog: catalog),
      );
      if (result == null) return;

      await repo.addExerciseToDay(
        planDayId: widget.dayId,
        exerciseId: result.exerciseId,
        sortOrder: nextOrder,
        sets: result.sets,
        repsMin: result.repsMin,
        repsMax: result.repsMax,
        restSeconds: result.restSeconds,
        notes: result.notes,
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add exercise: $error')),
        );
      }
    }
  }

  Future<void> _editExerciseNote(Map<String, dynamic> item) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final controller = TextEditingController(
      text: (item['notes'] as String?) ?? '',
    );
    final updated = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pinned exercise note'),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Cue, seat setting, or tempo',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (updated == null) return;
    try {
      await repo.updatePlanExerciseNotes(
        planExerciseId: item['id'] as String,
        notes: updated,
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update note: $error')),
        );
      }
    }
  }

  Future<void> _removeExercise(String planExerciseId) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.removeExerciseFromDay(planExerciseId);
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove exercise: $error')),
        );
      }
    }
  }

  Future<void> _editDayExercise(Map<String, dynamic> item) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final setsCtrl = TextEditingController(text: '${item['sets'] ?? 3}');
    final minCtrl = TextEditingController(text: '${item['reps_min'] ?? 8}');
    final maxCtrl = TextEditingController(text: '${item['reps_max'] ?? 12}');
    final restCtrl = TextEditingController(
      text: '${item['rest_seconds'] ?? 90}',
    );
    final notesCtrl = TextEditingController(text: '${item['notes'] ?? ''}');
    final strings = AppStrings.of(context);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          strings.isArabic ? 'تعديل التمرين' : 'Edit exercise targets',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: setsCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.isArabic ? 'الجولات' : 'Sets',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: minCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: strings.isArabic ? 'أقل تكرار' : 'Min reps',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: maxCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: strings.isArabic ? 'أعلى تكرار' : 'Max reps',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: restCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: strings.isArabic
                      ? 'الراحة (ثانية)'
                      : 'Rest (seconds)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: notesCtrl,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: strings.isArabic ? 'ملاحظة مثبتة' : 'Pinned note',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.save),
          ),
        ],
      ),
    );
    final setsVal = int.tryParse(setsCtrl.text.trim()) ?? 3;
    final minVal = int.tryParse(minCtrl.text.trim()) ?? 8;
    final maxVal = int.tryParse(maxCtrl.text.trim()) ?? 12;
    final restVal = int.tryParse(restCtrl.text.trim()) ?? 90;
    final noteVal = notesCtrl.text;
    for (final c in [setsCtrl, minCtrl, maxCtrl, restCtrl, notesCtrl]) {
      c.dispose();
    }
    if (saved != true) return;
    try {
      await repo.updatePlanExercise(
        planExerciseId: item['id'] as String,
        sets: setsVal.clamp(1, 20),
        repsMin: minVal.clamp(1, 100),
        repsMax: maxVal < minVal ? minVal : maxVal,
        restSeconds: restVal.clamp(0, 600),
        notes: noteVal,
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update exercise: $error')),
        );
      }
    }
  }

  Future<void> _moveExercise(
    List<Map<String, dynamic>> exercises,
    int index,
    int delta,
  ) async {
    final targetIndex = index + delta;
    if (targetIndex < 0 || targetIndex >= exercises.length) return;
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final first = exercises[index];
    final second = exercises[targetIndex];
    try {
      await repo.swapPlanExercisesOrder(
        firstId: first['id'] as String,
        firstOrder: (first['sort_order'] as num?)?.toInt() ?? (index + 1),
        secondId: second['id'] as String,
        secondOrder:
            (second['sort_order'] as num?)?.toInt() ?? (targetIndex + 1),
      );
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not reorder exercises: $error')),
        );
      }
    }
  }

  void _showInstructionsDialog(Map<String, dynamic> exercise) {
    final strings = AppStrings.of(context);
    final instructions = (exercise['instructions'] as String?)?.trim() ?? '';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${exercise['name'] ?? 'Exercise'}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                if (exercise['muscle_group'] != null)
                  Chip(label: Text('${exercise['muscle_group']}')),
                if (exercise['equipment'] != null)
                  Chip(label: Text('${exercise['equipment']}')),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              instructions.isEmpty
                  ? (strings.isArabic
                        ? 'حافظ على التحكم الكامل في النزول والطلوع مع تنفس منتظم.'
                        : 'Maintain controlled tempo through the full range of motion.')
                  : instructions,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.dayTitle)),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _exercisesFuture,
        builder: (_, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: FilledButton(
                onPressed: _refresh,
                child: const Text('Retry'),
              ),
            );
          }
          final exercises = snapshot.data ?? const [];
          return FitForgePage(
            child: ListView(
              shrinkWrap: true,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: FitForgeSectionTitle(
                        title: 'Exercises',
                        subtitle: 'Customize movements or start your session.',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _addExercise(exercises),
                      icon: const Icon(Icons.add),
                      label: const Text('Add exercise'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (exercises.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'No exercises in this day yet. Add one from the catalog.',
                      ),
                    ),
                  )
                else
                  ...exercises.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final item = entry.value;
                    final exercise =
                        item['exercises'] as Map<String, dynamic>? ?? {};
                    final note = (item['notes'] as String?)?.trim() ?? '';
                    final strings = AppStrings.of(context);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text('${exercise['name'] ?? 'Exercise'}'),
                        subtitle: Text(
                          note.isEmpty
                              ? '${item['sets'] ?? 0} sets • ${item['reps_min'] ?? '-'}-${item['reps_max'] ?? '-'} reps • ${item['rest_seconds'] ?? 0}s rest'
                              : '${item['sets'] ?? 0} sets • ${item['reps_min'] ?? '-'}-${item['reps_max'] ?? '-'} reps • ${item['rest_seconds'] ?? 0}s rest\nNote: $note',
                        ),
                        isThreeLine: note.isNotEmpty,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: strings.isArabic
                                  ? 'طريقة الأداء'
                                  : 'Instructions',
                              onPressed: () =>
                                  _showInstructionsDialog(exercise),
                              icon: const Icon(Icons.info_outline),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _editDayExercise(item);
                                } else if (action == 'note') {
                                  _editExerciseNote(item);
                                } else if (action == 'up') {
                                  _moveExercise(exercises, idx, -1);
                                } else if (action == 'down') {
                                  _moveExercise(exercises, idx, 1);
                                } else if (action == 'delete') {
                                  _removeExercise(item['id'] as String);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text(strings.edit),
                                ),
                                PopupMenuItem(
                                  value: 'note',
                                  child: Text(
                                    strings.isArabic
                                        ? 'تعديل الملاحظة'
                                        : 'Edit note',
                                  ),
                                ),
                                if (idx > 0)
                                  PopupMenuItem(
                                    value: 'up',
                                    child: Text(
                                      strings.isArabic
                                          ? 'تحريك للأعلى'
                                          : 'Move up',
                                    ),
                                  ),
                                if (idx < exercises.length - 1)
                                  PopupMenuItem(
                                    value: 'down',
                                    child: Text(
                                      strings.isArabic
                                          ? 'تحريك للأسفل'
                                          : 'Move down',
                                    ),
                                  ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(strings.delete),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: exercises.isEmpty
                      ? null
                      : () async {
                          final repo = ref.read(workoutRepositoryProvider);
                          if (repo == null) return;
                          final sessionId = await repo.startSession(
                            planId: widget.planId,
                          );
                          if (!context.mounted) return;
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => WorkoutSessionPage(
                                sessionId: sessionId,
                                dayTitle: widget.dayTitle,
                                exercises: exercises,
                              ),
                            ),
                          );
                        },
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('Start workout'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class WorkoutSessionPage extends ConsumerStatefulWidget {
  const WorkoutSessionPage({
    super.key,
    required this.sessionId,
    required this.dayTitle,
    required this.exercises,
  });
  final String sessionId;
  final String dayTitle;
  final List<Map<String, dynamic>> exercises;

  @override
  ConsumerState<WorkoutSessionPage> createState() => _WorkoutSessionPageState();
}

class _SetFieldGroup {
  _SetFieldGroup()
    : weight = TextEditingController(),
      reps = TextEditingController(),
      rir = TextEditingController();

  final TextEditingController weight;
  final TextEditingController reps;
  final TextEditingController rir;
  String setType = 'working';
  String? supersetGroup;
  bool done = false;

  void dispose() {
    weight.dispose();
    reps.dispose();
    rir.dispose();
  }
}

class _WorkoutSessionPageState extends ConsumerState<WorkoutSessionPage> {
  late final List<Map<String, dynamic>> _sessionExercises;
  final Map<String, List<_SetFieldGroup>> _fields = {};
  final _notesController = TextEditingController();
  Map<String, ExerciseHistorySnapshot> _snapshots = const {};
  bool _saving = false;

  Timer? _elapsedTimer;
  int _elapsedSeconds = 0;
  Timer? _restTimer;
  int _restRemainingSeconds = 0;
  int _restTargetSeconds = 90;
  bool _restRunning = false;

  @override
  void initState() {
    super.initState();
    _sessionExercises = List<Map<String, dynamic>>.from(widget.exercises);
    for (final item in _sessionExercises) {
      final id = item['exercise_id'] as String;
      final count = (item['sets'] as num?)?.toInt() ?? 1;
      _fields[id] = List.generate(count, (_) => _SetFieldGroup());
    }
    _elapsedTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
    Future.microtask(_loadHistoryAndDraft);
  }

  Future<void> _loadHistoryAndDraft() async {
    final draft = await WorkoutDraftStore.loadDraft(widget.sessionId);
    if (draft != null && mounted) {
      setState(() {
        final notes = draft['notes'] as String?;
        if (notes != null) _notesController.text = notes;
        final setsMap = draft['sets'];
        if (setsMap is Map) {
          for (final entry in setsMap.entries) {
            final exId = '${entry.key}';
            final rawList = entry.value;
            if (rawList is! List) continue;
            final list = _fields[exId];
            if (list == null) continue;
            for (var i = 0; i < rawList.length; i++) {
              final row = rawList[i];
              if (row is! Map) continue;
              if (i >= list.length) list.add(_SetFieldGroup());
              list[i].weight.text = '${row['weight'] ?? ''}';
              list[i].reps.text = '${row['reps'] ?? ''}';
              list[i].rir.text = '${row['rir'] ?? ''}';
              list[i].setType = '${row['set_type'] ?? 'working'}';
              final ss = row['superset'] as String?;
              list[i].supersetGroup = ss;
            }
          }
        }
      });
    }

    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    final ids = _sessionExercises
        .map((e) => e['exercise_id'] as String?)
        .whereType<String>()
        .toList();
    if (ids.isEmpty) return;
    try {
      final result = await repo.getLastPerformanceForExercises(ids);
      if (mounted) setState(() => _snapshots = result);
    } catch (_) {
      // Non-fatal: session remains fully usable without prior history.
    }
  }

  void _persistDraft() {
    final setsPayload = <String, List<Map<String, dynamic>>>{};
    for (final entry in _fields.entries) {
      setsPayload[entry.key] = entry.value
          .map(
            (s) => {
              'weight': s.weight.text,
              'reps': s.reps.text,
              'rir': s.rir.text,
              'set_type': s.setType,
              'superset': s.supersetGroup,
            },
          )
          .toList();
    }
    WorkoutDraftStore.saveDraft(widget.sessionId, {
      'notes': _notesController.text,
      'sets': setsPayload,
    });
  }

  @override
  void dispose() {
    _elapsedTimer?.cancel();
    _restTimer?.cancel();
    _notesController.dispose();
    for (final sets in _fields.values) {
      for (final set in sets) {
        set.dispose();
      }
    }
    super.dispose();
  }

  void _startRestTimer(int seconds) {
    _restTimer?.cancel();
    if (seconds <= 0) return;
    setState(() {
      _restTargetSeconds = seconds;
      _restRemainingSeconds = seconds;
      _restRunning = true;
    });
    _restTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_restRemainingSeconds <= 1) {
        timer.cancel();
        HapticFeedback.heavyImpact();
        setState(() {
          _restRemainingSeconds = 0;
          _restRunning = false;
        });
      } else {
        setState(() => _restRemainingSeconds--);
      }
    });
  }

  void _adjustRestTimer(int deltaSeconds) {
    if (!_restRunning) return;
    final next = (_restRemainingSeconds + deltaSeconds).clamp(5, 600);
    setState(() {
      _restRemainingSeconds = next;
      if (next > _restTargetSeconds) _restTargetSeconds = next;
    });
  }

  void _stopRestTimer() {
    _restTimer?.cancel();
    setState(() {
      _restRunning = false;
      _restRemainingSeconds = 0;
    });
  }

  Future<void> _addSessionExercise() async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    try {
      final catalog = await repo.getExerciseCatalog();
      if (!mounted) return;
      final picked = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _ExercisePickerDialog(catalog: catalog),
      );
      if (picked == null) return;
      final id = picked['id'] as String;
      setState(() {
        if (!_fields.containsKey(id)) {
          _sessionExercises.add({
            'exercise_id': id,
            'sets': 3,
            'reps_min': 8,
            'reps_max': 12,
            'rest_seconds': 90,
            'exercises': picked,
          });
          _fields[id] = List.generate(3, (_) => _SetFieldGroup());
        }
      });
      _loadHistoryAndDraft();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not add exercise: $error')),
        );
      }
    }
  }

  Future<void> _swapExercise(int index) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) return;
    try {
      final catalog = await repo.getExerciseCatalog();
      if (!mounted) return;
      final currentEx =
          _sessionExercises[index]['exercises'] as Map<String, dynamic>?;
      final preferredMuscle = currentEx?['muscle_group'] as String?;
      final picked = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => _ExercisePickerDialog(
          catalog: catalog,
          preferredMuscle: preferredMuscle,
        ),
      );
      if (picked == null) return;
      final newId = picked['id'] as String;
      final oldId = _sessionExercises[index]['exercise_id'] as String;
      if (newId == oldId) return;
      setState(() {
        final oldSets = _fields.remove(oldId);
        if (oldSets != null) {
          for (final s in oldSets) {
            s.dispose();
          }
        }
        _sessionExercises[index] = {
          ..._sessionExercises[index],
          'exercise_id': newId,
          'exercises': picked,
        };
        _fields[newId] = List.generate(
          (_sessionExercises[index]['sets'] as num?)?.toInt() ?? 3,
          (_) => _SetFieldGroup(),
        );
      });
      _loadHistoryAndDraft();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not swap exercise: $error')),
        );
      }
    }
  }

  void _addSet(String exerciseId) {
    setState(() {
      _fields.putIfAbsent(exerciseId, () => []).add(_SetFieldGroup());
    });
  }

  void _stepWeight(_SetFieldGroup group, double delta) {
    final current = double.tryParse(group.weight.text.trim()) ?? 0;
    final next = (current + delta).clamp(0, 1000).toDouble();
    setState(() {
      group.weight.text = next % 1 == 0
          ? next.toStringAsFixed(0)
          : next.toStringAsFixed(1);
    });
  }

  void _fillPreviousSets(String exerciseId) {
    final snapshot = _snapshots[exerciseId];
    final sets = _fields[exerciseId];
    if (snapshot == null || sets == null || snapshot.lastSets.isEmpty) return;
    final unitSystem = ref.read(unitSystemProvider);

    setState(() {
      for (var i = 0; i < sets.length; i++) {
        final prev = i < snapshot.lastSets.length
            ? snapshot.lastSets[i]
            : snapshot.lastSets.last;
        if (prev.weightKg != null) {
          final disp = UnitConverter.kgToDisplay(prev.weightKg!, unitSystem);
          sets[i].weight.text = disp % 1 == 0
              ? disp.toStringAsFixed(0)
              : disp.toStringAsFixed(1);
        }
        if (prev.reps != null) {
          sets[i].reps.text = '${prev.reps}';
        }
        if (prev.rir != null) {
          sets[i].rir.text = prev.rir! % 1 == 0
              ? prev.rir!.toStringAsFixed(0)
              : prev.rir!.toStringAsFixed(1);
        }
      }
    });
  }

  void _showSessionInstructions(Map<String, dynamic> exercise) {
    final strings = AppStrings.of(context);
    final instructions = (exercise['instructions'] as String?)?.trim() ?? '';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${exercise['name'] ?? 'Exercise'}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                if (exercise['muscle_group'] != null)
                  Chip(label: Text('${exercise['muscle_group']}')),
                if (exercise['equipment'] != null)
                  Chip(label: Text('${exercise['equipment']}')),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              instructions.isEmpty
                  ? (strings.isArabic
                        ? 'حافظ على التحكم الكامل في النزول والطلوع مع تنفس منتظم.'
                        : 'Maintain controlled tempo through the full range of motion.')
                  : instructions,
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.close),
          ),
        ],
      ),
    );
  }

  Future<void> _showPlateCalculator(double initialWeightKg) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _PlateCalculatorDialog(
        initialKg: initialWeightKg > 0 ? initialWeightKg : 60,
      ),
    );
  }

  Future<void> _complete() async {
    final repo = ref.read(workoutRepositoryProvider);
    if (repo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supabase is not configured.')),
      );
      return;
    }

    var loggedCount = 0;
    for (final item in _sessionExercises) {
      final id = item['exercise_id'] as String;
      final sets = _fields[id] ?? const [];
      for (var i = 0; i < sets.length; i++) {
        final set = sets[i];
        final rawReps = set.reps.text.trim();
        final rawWeight = set.weight.text.trim();
        final rawRir = set.rir.text.trim();
        if (rawReps.isEmpty && rawWeight.isEmpty && rawRir.isEmpty) continue;

        final reps = rawReps.isEmpty ? null : int.tryParse(rawReps);
        final weight = rawWeight.isEmpty ? null : double.tryParse(rawWeight);
        final rir = rawRir.isEmpty ? null : double.tryParse(rawRir);
        if ((rawReps.isNotEmpty && reps == null) ||
            (rawWeight.isNotEmpty && weight == null) ||
            (rawRir.isNotEmpty && rir == null)) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Enter valid numbers for all filled set fields.'),
            ),
          );
          return;
        }
        try {
          WorkoutValidator.validateSetInput(
            setNumber: i + 1,
            reps: reps,
            weightKg: weight,
            rir: rir,
          );
        } catch (error) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('$error')));
          return;
        }
        loggedCount++;
      }
    }

    if (loggedCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Log at least one set before completing the workout.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final unitSystem = ref.read(unitSystemProvider);
      final loggedByExercise =
          <String, List<({double? weightKg, int? reps})>>{};
      final exerciseNames = <String, String>{};
      for (final item in _sessionExercises) {
        final id = item['exercise_id'] as String;
        final ex = item['exercises'] as Map<String, dynamic>?;
        exerciseNames[id] = '${ex?['name'] ?? 'Exercise'}';
        final sets = _fields[id] ?? const [];
        for (var i = 0; i < sets.length; i++) {
          final set = sets[i];
          final reps = int.tryParse(set.reps.text.trim());
          final rawWeight = double.tryParse(set.weight.text.trim());
          final weightKg = rawWeight == null
              ? null
              : UnitConverter.displayToKg(rawWeight, unitSystem);
          final rir = double.tryParse(set.rir.text.trim());
          if (reps == null && weightKg == null && rir == null) continue;
          loggedByExercise.putIfAbsent(id, () => []).add((
            weightKg: weightKg,
            reps: reps,
          ));
          await repo.logSet(
            workoutLogId: widget.sessionId,
            exerciseId: id,
            setNumber: i + 1,
            reps: reps,
            weightKg: weightKg,
            rir: rir,
            setType: set.setType,
            supersetGroup: set.supersetGroup,
          );
        }
      }
      await repo.completeSession(
        widget.sessionId,
        notes: _notesController.text,
        durationSeconds: _elapsedSeconds,
      );
      await WorkoutDraftStore.clearDraft(widget.sessionId);
      ref.invalidate(recentWorkoutSessionsProvider);
      if (!mounted) return;

      final prs = WorkoutPrDetector.detectNewPrs(
        baselines: _snapshots,
        exerciseNames: exerciseNames,
        loggedByExercise: loggedByExercise,
      );
      if (prs.isNotEmpty) {
        HapticFeedback.heavyImpact();
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.emoji_events_rounded, color: FitForgeColors.lime),
                SizedBox(width: 8),
                Expanded(child: Text('New Personal Records!')),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: prs
                  .map(
                    (pr) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        '${pr.exerciseName}: ${pr.weightKg.toStringAsFixed(1)} kg × ${pr.reps} (Est. 1RM ${pr.estimated1RmKg.toStringAsFixed(1)} kg)',
                      ),
                    ),
                  )
                  .toList(),
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Awesome'),
              ),
            ],
          ),
        );
      }

      if (!mounted) return;
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/progress');
      } else {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not save workout: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatDuration(int total) {
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final unitSystem = ref.watch(unitSystemProvider);
    final wUnit = UnitConverter.weightUnit(unitSystem);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.dayTitle),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: Chip(
                avatar: const Icon(
                  Icons.schedule_rounded,
                  size: 16,
                  color: FitForgeColors.mint,
                ),
                label: Text(_formatDuration(_elapsedSeconds)),
              ),
            ),
          ),
        ],
      ),
      body: FitForgePage(
        child: ListView(
          shrinkWrap: true,
          children: [
            RestTimerCard(
              remainingSeconds: _restRemainingSeconds,
              targetSeconds: _restTargetSeconds,
              running: _restRunning,
              onStart: _startRestTimer,
              onAdjust: _adjustRestTimer,
              onStop: _stopRestTimer,
            ),
            const SizedBox(height: 16),
            if (_sessionExercises.isEmpty)
              Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.isArabic
                            ? 'ابدأ بإضافة التمارين إلى جلستك الحرة.'
                            : 'Add exercises to your session to begin logging sets.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton.tonalIcon(
                        onPressed: _addSessionExercise,
                        icon: const Icon(Icons.add),
                        label: Text(strings.addExercise),
                      ),
                    ],
                  ),
                ),
              ),
            ..._sessionExercises.asMap().entries.map((exEntry) {
              final exIndex = exEntry.key;
              final item = exEntry.value;
              final exercise = item['exercises'] as Map<String, dynamic>? ?? {};
              final exerciseId = item['exercise_id'] as String;
              final sets = _fields[exerciseId] ?? const [];
              final restSeconds = (item['rest_seconds'] as num?)?.toInt() ?? 90;
              final repsMin = (item['reps_min'] as num?)?.toInt();
              final repsMax = (item['reps_max'] as num?)?.toInt();
              final pinnedNote = (item['notes'] as String?)?.trim() ?? '';
              final snapshot = _snapshots[exerciseId];
              final suggestedKg = snapshot?.suggestedWeightKg(
                targetRepsMax: repsMax,
              );
              final initialPlateWeight =
                  double.tryParse(
                    sets.isNotEmpty ? sets.first.weight.text.trim() : '',
                  ) ??
                  suggestedKg ??
                  60;

              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${exercise['name'] ?? 'Exercise'}',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                if (repsMin != null && repsMax != null)
                                  Text(
                                    'Target: $repsMin–$repsMax reps',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(color: FitForgeColors.muted),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: strings.isArabic
                                ? 'طريقة الأداء'
                                : 'Instructions',
                            onPressed: () => _showSessionInstructions(exercise),
                            icon: const Icon(Icons.info_outline),
                          ),
                          IconButton(
                            tooltip: strings.swapExercise,
                            onPressed: () => _swapExercise(exIndex),
                            icon: const Icon(Icons.swap_horiz_rounded),
                          ),
                          IconButton(
                            tooltip: 'Plate calculator',
                            onPressed: () =>
                                _showPlateCalculator(initialPlateWeight),
                            icon: const Icon(Icons.calculate_outlined),
                          ),
                          TextButton.icon(
                            onPressed: () => _startRestTimer(restSeconds),
                            icon: const Icon(Icons.timer_outlined, size: 18),
                            label: Text('${restSeconds}s'),
                          ),
                        ],
                      ),
                      if (pinnedNote.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: FitForgeColors.surfaceStrong,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: FitForgeColors.outline),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.push_pin_outlined,
                                size: 15,
                                color: FitForgeColors.mint,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  pinnedNote,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (snapshot != null && snapshot.lastSets.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (suggestedKg != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: FitForgeColors.surfaceStrong,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: FitForgeColors.lime.withValues(
                                      alpha: 0.4,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  'Next target: ${suggestedKg.toStringAsFixed(1)} kg',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: FitForgeColors.lime,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            TextButton.icon(
                              onPressed: () => _fillPreviousSets(exerciseId),
                              icon: const Icon(Icons.history, size: 16),
                              label: const Text('Fill previous'),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      ...sets.asMap().entries.map((entry) {
                        final f = entry.value;
                        final prevSet =
                            snapshot != null &&
                                entry.key < snapshot.lastSets.length
                            ? snapshot.lastSets[entry.key]
                            : null;
                        final typedWeightRaw = double.tryParse(
                          f.weight.text.trim(),
                        );
                        final typedWeightKg = typedWeightRaw == null
                            ? null
                            : UnitConverter.displayToKg(
                                typedWeightRaw,
                                unitSystem,
                              );
                        final typedReps = int.tryParse(f.reps.text.trim());
                        final isPr = WorkoutPrDetector.isLivePr(
                          baseline: snapshot,
                          weightKg: typedWeightKg,
                          reps: typedReps,
                        );
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    child: Text('${entry.key + 1}'),
                                  ),
                                  Expanded(
                                    child: TextField(
                                      controller: f.weight,
                                      onChanged: (_) {
                                        setState(() {});
                                        _persistDraft();
                                      },
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: InputDecoration(
                                        labelText: wUnit,
                                        hintText: prevSet?.weightKg == null
                                            ? null
                                            : UnitConverter.kgToDisplay(
                                                prevSet!.weightKg!,
                                                unitSystem,
                                              ).toStringAsFixed(0),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: f.reps,
                                      onChanged: (_) {
                                        setState(() {});
                                        _persistDraft();
                                      },
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        labelText: 'reps',
                                        hintText: prevSet?.reps?.toString(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: TextField(
                                      controller: f.rir,
                                      onChanged: (_) => _persistDraft(),
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      decoration: const InputDecoration(
                                        labelText: 'RIR',
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Mark set complete & start rest',
                                    onPressed: () {
                                      setState(() => f.done = !f.done);
                                      if (f.done) _startRestTimer(restSeconds);
                                    },
                                    icon: Icon(
                                      f.done
                                          ? Icons.check_circle
                                          : Icons.radio_button_unchecked,
                                      color: f.done
                                          ? FitForgeColors.lime
                                          : FitForgeColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const SizedBox(width: 24),
                                  InkWell(
                                    onTap: () {
                                      _stepWeight(f, -2.5);
                                      _persistDraft();
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        '−2.5 kg',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: FitForgeColors.muted,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    onTap: () {
                                      _stepWeight(f, 2.5);
                                      _persistDraft();
                                    },
                                    borderRadius: BorderRadius.circular(8),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        '+2.5 kg',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: FitForgeColors.mint,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  PopupMenuButton<String>(
                                    tooltip: 'Set type',
                                    onSelected: (value) {
                                      setState(() => f.setType = value);
                                      _persistDraft();
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'working',
                                        child: Text('Normal'),
                                      ),
                                      PopupMenuItem(
                                        value: 'warmup',
                                        child: Text('Warmup (W)'),
                                      ),
                                      PopupMenuItem(
                                        value: 'drop',
                                        child: Text('Drop set (D)'),
                                      ),
                                      PopupMenuItem(
                                        value: 'failure',
                                        child: Text('Failure (F)'),
                                      ),
                                    ],
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        f.setType == 'working'
                                            ? 'Type'
                                            : f.setType.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: f.setType == 'working'
                                              ? FitForgeColors.muted
                                              : FitForgeColors.lime,
                                        ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Superset',
                                    onSelected: (value) {
                                      setState(() {
                                        f.supersetGroup = value == 'none'
                                            ? null
                                            : value;
                                      });
                                      _persistDraft();
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'none',
                                        child: Text('No superset'),
                                      ),
                                      PopupMenuItem(
                                        value: 'A',
                                        child: Text('Superset A'),
                                      ),
                                      PopupMenuItem(
                                        value: 'B',
                                        child: Text('Superset B'),
                                      ),
                                      PopupMenuItem(
                                        value: 'C',
                                        child: Text('Superset C'),
                                      ),
                                    ],
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      child: Text(
                                        f.supersetGroup == null
                                            ? 'SS'
                                            : 'SS:${f.supersetGroup}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: f.supersetGroup == null
                                              ? FitForgeColors.muted
                                              : FitForgeColors.mint,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (prevSet != null)
                                    Text(
                                      'Last: ${prevSet.formatCompact()}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: FitForgeColors.muted,
                                      ),
                                    ),
                                  if (isPr) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: FitForgeColors.lime,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: const Text(
                                        'PR',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.black,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton.icon(
                          onPressed: () => _addSet(exerciseId),
                          icon: const Icon(Icons.add),
                          label: const Text('Add set'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (_sessionExercises.isNotEmpty) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: _addSessionExercise,
                  icon: const Icon(Icons.add),
                  label: Text(strings.addExercise),
                ),
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _notesController,
              onChanged: (_) => _persistDraft(),
              decoration: InputDecoration(
                labelText: strings.isArabic
                    ? 'ملاحظات الجلسة (اختياري)'
                    : 'Session notes (optional)',
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _complete,
              child: _saving
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(strings.completeWorkout),
            ),
          ],
        ),
      ),
    );
  }
}

class RestTimerCard extends StatelessWidget {
  const RestTimerCard({
    super.key,
    required this.remainingSeconds,
    required this.targetSeconds,
    required this.running,
    required this.onStart,
    required this.onStop,
    this.onAdjust,
  });

  final int remainingSeconds;
  final int targetSeconds;
  final bool running;
  final ValueChanged<int> onStart;
  final ValueChanged<int>? onAdjust;
  final VoidCallback onStop;

  String _format(int total) {
    final minutes = (total ~/ 60).toString().padLeft(2, '0');
    final seconds = (total % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final progress = targetSeconds > 0 && running
        ? (remainingSeconds / targetSeconds).clamp(0.0, 1.0)
        : 0.0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.timer_rounded, color: FitForgeColors.lime),
                    const SizedBox(width: 8),
                    Text(
                      running
                          ? strings.restRemaining(_format(remainingSeconds))
                          : strings.restTimerTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                if (running)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onAdjust != null) ...[
                        TextButton(
                          onPressed: () => onAdjust!(-15),
                          child: const Text('−15s'),
                        ),
                        TextButton(
                          onPressed: () => onAdjust!(15),
                          child: const Text('+15s'),
                        ),
                      ],
                      TextButton(onPressed: onStop, child: Text(strings.stop)),
                    ],
                  ),
              ],
            ),
            if (running) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [60, 90, 120, 180]
                  .map(
                    (seconds) => OutlinedButton(
                      onPressed: () => onStart(seconds),
                      child: Text('${seconds}s'),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanFormResult {
  const _PlanFormResult({
    required this.name,
    required this.description,
    required this.goal,
    required this.daysPerWeek,
  });

  final String name;
  final String description;
  final String goal;
  final int daysPerWeek;
}

class _PlanDialog extends StatefulWidget {
  const _PlanDialog({this.existing});
  final Map<String, dynamic>? existing;

  @override
  State<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<_PlanDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late String _goal;
  late int _daysPerWeek;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: widget.existing?['name'] as String? ?? '',
    );
    _description = TextEditingController(
      text: widget.existing?['description'] as String? ?? '',
    );
    _goal = widget.existing?['goal'] as String? ?? 'muscle_gain';
    _daysPerWeek = (widget.existing?['days_per_week'] as num?)?.toInt() ?? 3;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? 'New workout plan' : 'Edit workout plan',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Plan name'),
                validator: WorkoutValidator.validatePlanName,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _goal,
                decoration: const InputDecoration(labelText: 'Goal'),
                items: const [
                  DropdownMenuItem(
                    value: 'muscle_gain',
                    child: Text('Build muscle'),
                  ),
                  DropdownMenuItem(value: 'fat_loss', child: Text('Lose fat')),
                  DropdownMenuItem(
                    value: 'recomposition',
                    child: Text('Recomposition'),
                  ),
                  DropdownMenuItem(
                    value: 'maintenance',
                    child: Text('Maintain'),
                  ),
                  DropdownMenuItem(
                    value: 'performance',
                    child: Text('Performance'),
                  ),
                ],
                onChanged: (v) => setState(() => _goal = v!),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _daysPerWeek,
                decoration: const InputDecoration(labelText: 'Days per week'),
                items: List.generate(7, (i) => i + 1)
                    .map(
                      (d) => DropdownMenuItem(value: d, child: Text('$d days')),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _daysPerWeek = v!),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _PlanFormResult(
                name: _name.text,
                description: _description.text,
                goal: _goal,
                daysPerWeek: _daysPerWeek,
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _DayFormResult {
  const _DayFormResult({
    required this.dayNumber,
    required this.title,
    required this.notes,
  });
  final int dayNumber;
  final String title;
  final String notes;
}

class _DayDialog extends StatefulWidget {
  const _DayDialog({required this.initialDayNumber});
  final int initialDayNumber;

  @override
  State<_DayDialog> createState() => _DayDialogState();
}

class _DayDialogState extends State<_DayDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  late int _dayNumber;

  @override
  void initState() {
    super.initState();
    _dayNumber = widget.initialDayNumber;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add training day'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: _dayNumber,
                decoration: const InputDecoration(labelText: 'Day number'),
                items: List.generate(7, (i) => i + 1)
                    .map(
                      (d) => DropdownMenuItem(value: d, child: Text('Day $d')),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _dayNumber = v!),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: WorkoutValidator.validateDayTitle,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _DayFormResult(
                dayNumber: _dayNumber,
                title: _title.text,
                notes: _notes.text,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _DayExerciseFormResult {
  const _DayExerciseFormResult({
    required this.exerciseId,
    required this.sets,
    required this.repsMin,
    required this.repsMax,
    required this.restSeconds,
    this.notes,
  });

  final String exerciseId;
  final int sets;
  final int repsMin;
  final int repsMax;
  final int restSeconds;
  final String? notes;
}

class _AddExerciseDialog extends StatefulWidget {
  const _AddExerciseDialog({required this.catalog});
  final List<Map<String, dynamic>> catalog;

  @override
  State<_AddExerciseDialog> createState() => _AddExerciseDialogState();
}

class _AddExerciseDialogState extends State<_AddExerciseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _sets = TextEditingController(text: '3');
  final _repsMin = TextEditingController(text: '8');
  final _repsMax = TextEditingController(text: '12');
  final _rest = TextEditingController(text: '90');
  final _notes = TextEditingController();
  String? _exerciseId;

  @override
  void initState() {
    super.initState();
    if (widget.catalog.isNotEmpty) {
      _exerciseId = widget.catalog.first['id'] as String?;
    }
  }

  @override
  void dispose() {
    for (final c in [_sets, _repsMin, _repsMax, _rest, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add exercise'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _exerciseId,
                decoration: const InputDecoration(labelText: 'Exercise'),
                items: widget.catalog
                    .map(
                      (ex) => DropdownMenuItem(
                        value: ex['id'] as String,
                        child: Text('${ex['name']}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _exerciseId = v),
                validator: (v) => v == null ? 'Select an exercise' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _sets,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Sets'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n < 1 || n > 20 ? 'Enter 1–20' : null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _repsMin,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Min reps'),
                      validator: (v) {
                        final n = int.tryParse(v ?? '');
                        return n == null || n < 1 ? 'Invalid' : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _repsMax,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Max reps'),
                      validator: (v) {
                        final max = int.tryParse(v ?? '');
                        final min = int.tryParse(_repsMin.text);
                        return max == null || (min != null && max < min)
                            ? 'Invalid'
                            : null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _rest,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Rest (seconds)'),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  return n == null || n < 0 || n > 600 ? 'Enter 0–600' : null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _notes,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Pinned note (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate() || _exerciseId == null) {
              return;
            }
            Navigator.pop(
              context,
              _DayExerciseFormResult(
                exerciseId: _exerciseId!,
                sets: int.parse(_sets.text),
                repsMin: int.parse(_repsMin.text),
                repsMax: int.parse(_repsMax.text),
                restSeconds: int.parse(_rest.text),
                notes: _notes.text,
              ),
            );
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _PlateCalculatorDialog extends StatefulWidget {
  const _PlateCalculatorDialog({required this.initialKg});

  final double initialKg;

  @override
  State<_PlateCalculatorDialog> createState() => _PlateCalculatorDialogState();
}

class _PlateCalculatorDialogState extends State<_PlateCalculatorDialog> {
  late final TextEditingController _targetController;
  double _barKg = 20;

  @override
  void initState() {
    super.initState();
    _targetController = TextEditingController(
      text: widget.initialKg % 1 == 0
          ? widget.initialKg.toStringAsFixed(0)
          : widget.initialKg.toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _targetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final target = double.tryParse(_targetController.text.trim()) ?? _barKg;
    final breakdown = BarbellPlateCalculator.calculate(
      targetKg: target,
      barKg: _barKg,
    );

    return AlertDialog(
      title: const Text('Barbell plate calculator'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _targetController,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Target weight (kg)',
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [20.0, 15.0].map((bar) {
                final selected = _barKg == bar;
                return ChoiceChip(
                  label: Text('${bar.toStringAsFixed(0)} kg bar'),
                  selected: selected,
                  onSelected: (_) => setState(() => _barKg = bar),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              breakdown.platesPerSide.isEmpty
                  ? 'No plates needed (bar weight only).'
                  : 'Load each side:',
              style: Theme.of(
                context,
              ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (breakdown.platesPerSide.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: breakdown.platesPerSide
                    .map(
                      (p) => Chip(
                        label: Text(
                          '${p % 1 == 0 ? p.toStringAsFixed(0) : p.toStringAsFixed(2)} kg',
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
            if (breakdown.remainderKg > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Closest load: ${breakdown.achievableKg.toStringAsFixed(1)} kg',
                style: const TextStyle(color: FitForgeColors.muted),
              ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _SmartGeneratorDialog extends StatefulWidget {
  const _SmartGeneratorDialog({required this.strings});
  final AppStrings strings;

  @override
  State<_SmartGeneratorDialog> createState() => _SmartGeneratorDialogState();
}

class _SmartGeneratorDialogState extends State<_SmartGeneratorDialog> {
  String _focus = 'balanced';
  String _equipment = 'all';
  int _count = 5;

  @override
  Widget build(BuildContext context) {
    final ar = widget.strings.isArabic;
    return AlertDialog(
      title: Text(widget.strings.smartWorkoutGenerator),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _focus,
              decoration: InputDecoration(
                labelText: ar ? 'التركيز العضلي' : 'Workout focus',
              ),
              items: [
                DropdownMenuItem(
                  value: 'balanced',
                  child: Text(ar ? 'جسم كامل متوازن' : 'Full body balanced'),
                ),
                DropdownMenuItem(
                  value: 'push',
                  child: Text(ar ? 'دفع (صدر / كتف / ذراع)' : 'Push'),
                ),
                DropdownMenuItem(
                  value: 'pull',
                  child: Text(ar ? 'سحب (ظهر / ذراع)' : 'Pull'),
                ),
                DropdownMenuItem(
                  value: 'upper',
                  child: Text(ar ? 'علوي (Upper)' : 'Upper body'),
                ),
                DropdownMenuItem(
                  value: 'lower',
                  child: Text(ar ? 'سفلي (Lower)' : 'Lower body'),
                ),
              ],
              onChanged: (v) => setState(() => _focus = v ?? 'balanced'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _equipment,
              decoration: InputDecoration(
                labelText: ar ? 'الأدوات المتاحة' : 'Equipment',
              ),
              items: [
                DropdownMenuItem(
                  value: 'all',
                  child: Text(ar ? 'نادي كامل' : 'Full gym (all)'),
                ),
                DropdownMenuItem(
                  value: 'dumbbell',
                  child: Text(ar ? 'دمبل فقط' : 'Dumbbell'),
                ),
                DropdownMenuItem(
                  value: 'barbell',
                  child: Text(ar ? 'بار فقط' : 'Barbell'),
                ),
                DropdownMenuItem(
                  value: 'cable',
                  child: Text(ar ? 'كيبل' : 'Cable'),
                ),
                DropdownMenuItem(
                  value: 'bodyweight',
                  child: Text(ar ? 'وزن الجسم' : 'Bodyweight'),
                ),
              ],
              onChanged: (v) => setState(() => _equipment = v ?? 'all'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _count,
              decoration: InputDecoration(
                labelText: ar ? 'عدد التمارين' : 'Exercise count',
              ),
              items: [3, 4, 5, 6]
                  .map((n) => DropdownMenuItem(value: n, child: Text('$n')))
                  .toList(),
              onChanged: (v) => setState(() => _count = v ?? 5),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.strings.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, (
            focus: _focus,
            equipment: _equipment,
            count: _count,
          )),
          child: Text(ar ? 'توليد وبدء' : 'Generate & start'),
        ),
      ],
    );
  }
}

class _CreateCustomExerciseDialog extends StatefulWidget {
  const _CreateCustomExerciseDialog({required this.strings});
  final AppStrings strings;

  @override
  State<_CreateCustomExerciseDialog> createState() =>
      _CreateCustomExerciseDialogState();
}

class _CreateCustomExerciseDialogState
    extends State<_CreateCustomExerciseDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _instructions = TextEditingController();
  String _muscle = 'chest';
  String _equipment = 'dumbbell';

  @override
  void dispose() {
    _name.dispose();
    _instructions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.strings.isArabic;
    return AlertDialog(
      title: Text(widget.strings.createCustomExercise),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: ar ? 'اسم التمرين' : 'Exercise name',
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? (ar ? 'مطلوب' : 'Required')
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _muscle,
                decoration: InputDecoration(
                  labelText: ar ? 'المجموعة العضلية' : 'Muscle group',
                ),
                items: const [
                  DropdownMenuItem(value: 'chest', child: Text('Chest')),
                  DropdownMenuItem(
                    value: 'upper_back',
                    child: Text('Upper back'),
                  ),
                  DropdownMenuItem(
                    value: 'shoulders',
                    child: Text('Shoulders'),
                  ),
                  DropdownMenuItem(value: 'legs', child: Text('Legs')),
                  DropdownMenuItem(value: 'arms', child: Text('Arms')),
                  DropdownMenuItem(value: 'core', child: Text('Core')),
                ],
                onChanged: (v) => setState(() => _muscle = v ?? 'chest'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _equipment,
                decoration: InputDecoration(
                  labelText: ar ? 'الأداة' : 'Equipment',
                ),
                items: const [
                  DropdownMenuItem(value: 'barbell', child: Text('Barbell')),
                  DropdownMenuItem(value: 'dumbbell', child: Text('Dumbbell')),
                  DropdownMenuItem(value: 'cable', child: Text('Cable')),
                  DropdownMenuItem(value: 'machine', child: Text('Machine')),
                  DropdownMenuItem(
                    value: 'bodyweight',
                    child: Text('Bodyweight'),
                  ),
                ],
                onChanged: (v) => setState(() => _equipment = v ?? 'dumbbell'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _instructions,
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: ar
                      ? 'تعليمات الأداء (اختياري)'
                      : 'Instructions (optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, (
              name: _name.text.trim(),
              muscle: _muscle,
              equipment: _equipment,
              instructions: _instructions.text.trim(),
            ));
          },
          child: Text(widget.strings.save),
        ),
      ],
    );
  }
}

class _ExercisePickerDialog extends StatefulWidget {
  const _ExercisePickerDialog({required this.catalog, this.preferredMuscle});
  final List<Map<String, dynamic>> catalog;
  final String? preferredMuscle;

  @override
  State<_ExercisePickerDialog> createState() => _ExercisePickerDialogState();
}

class _ExercisePickerDialogState extends State<_ExercisePickerDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final items = widget.catalog.where((ex) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      return '${ex['name']} ${ex['muscle_group']} ${ex['equipment']}'
          .toLowerCase()
          .contains(q);
    }).toList();

    if (widget.preferredMuscle != null) {
      items.sort((a, b) {
        final aMatch = a['muscle_group'] == widget.preferredMuscle ? 0 : 1;
        final bMatch = b['muscle_group'] == widget.preferredMuscle ? 0 : 1;
        return aMatch.compareTo(bMatch);
      });
    }

    return AlertDialog(
      title: Text(
        widget.preferredMuscle != null
            ? strings.swapExercise
            : strings.addExercise,
      ),
      content: SizedBox(
        width: 420,
        height: 360,
        child: Column(
          children: [
            TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                labelText: strings.isArabic
                    ? 'ابحث بالاسم أو العضلة'
                    : 'Search exercise or muscle',
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final ex = items[index];
                  return ListTile(
                    title: Text('${ex['name']}'),
                    subtitle: Text(
                      '${ex['muscle_group'] ?? ''} • ${ex['equipment'] ?? ''}',
                    ),
                    onTap: () => Navigator.pop(context, ex),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
      ],
    );
  }
}
