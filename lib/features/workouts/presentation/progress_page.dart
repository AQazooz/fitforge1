import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../app/responsive.dart';
import '../../../core/config/supabase_config.dart';
import '../../biometrics/data/biometrics_repository.dart';
import '../data/progress_repository.dart';
import 'workouts_page.dart';

class ProgressBundle {
  const ProgressBundle({
    required this.history,
    required this.exerciseSets,
    required this.biometrics,
  });

  final List<Map<String, dynamic>> history;
  final List<Map<String, dynamic>> exerciseSets;
  final List<Map<String, dynamic>> biometrics;
}

final progressRepositoryProvider = Provider<ProgressRepository?>((ref) {
  final client = SupabaseConfig.client;
  return client == null ? null : ProgressRepository(client);
});

final biometricsProgressRepositoryProvider = Provider<BiometricsRepository?>((
  ref,
) {
  final client = SupabaseConfig.client;
  return client == null ? null : BiometricsRepository(client);
});

final progressBundleProvider = FutureProvider<ProgressBundle>((ref) async {
  final progressRepo = ref.watch(progressRepositoryProvider);
  final bioRepo = ref.watch(biometricsProgressRepositoryProvider);
  if (progressRepo == null || bioRepo == null) {
    throw StateError('Supabase is not configured.');
  }

  final results = await Future.wait([
    progressRepo.getHistory(),
    progressRepo.getExerciseProgress(),
    bioRepo.getHistory(limit: 20),
  ]);

  return ProgressBundle(
    history: results[0],
    exerciseSets: results[1],
    biometrics: results[2],
  );
});

class ProgressPage extends ConsumerWidget {
  const ProgressPage({super.key});

  String _formatDate(String? value) {
    if (value == null) return '-';
    final date = DateTime.tryParse(value)?.toLocal();
    if (date == null) return '-';
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatDelta(double? delta, String unit) {
    if (delta == null) return 'Baseline';
    final sign = delta > 0 ? '+' : '';
    return '$sign${delta.toStringAsFixed(1)} $unit';
  }

  Future<void> _showExerciseChart(
    BuildContext context,
    ExerciseHighlight item,
    List<Map<String, dynamic>> allSets,
  ) async {
    final series = ProgressSummary.exercise1RmSeries(allSets, item.name);
    final strings = AppStrings.of(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.name),
        content: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${strings.bestEst1RmLabel}: ${item.bestEstimated1RmKg.toStringAsFixed(1)} kg • Best ${item.bestWeightKg.toStringAsFixed(1)} kg',
              ),
              const SizedBox(height: 14),
              if (series.isEmpty)
                const Text('No dated 1RM points recorded yet.')
              else
                SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: CustomPaint(
                    painter: _LineTrendPainter(
                      values: series,
                      color: FitForgeColors.lime,
                    ),
                  ),
                ),
            ],
          ),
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

  Future<void> _showSessionDetail(
    BuildContext context,
    WidgetRef ref,
    Map<String, dynamic> session,
  ) async {
    final strings = AppStrings.of(context);
    final plan = session['workout_plans'];
    final planName = plan is Map<String, dynamic>
        ? (plan['name'] as String?) ?? 'Workout session'
        : 'Workout session';
    final rawSets = session['workout_log_sets'];
    final sets = rawSets is List
        ? List<Map<String, dynamic>>.from(
            rawSets.whereType<Map<String, dynamic>>(),
          )
        : <Map<String, dynamic>>[];
    final dur = (session['duration_seconds'] as num?)?.toInt();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(planName),
        content: SizedBox(
          width: 400,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_formatDate(session['started_at'] as String?)}${dur != null ? ' • ${(dur ~/ 60)} min' : ''}',
                  style: const TextStyle(color: FitForgeColors.muted),
                ),
                const SizedBox(height: 12),
                if (sets.isEmpty)
                  const Text('No sets recorded in this session.')
                else
                  ...sets.map((s) {
                    final ex = s['exercises'] as Map<String, dynamic>?;
                    final setType = '${s['set_type'] ?? 'working'}';
                    final tag = setType == 'working' ? '' : ' [$setType]';
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        '${ex?['name'] ?? 'Exercise'} #${s['set_number'] ?? '-'}$tag: ${s['weight_kg'] ?? '-'} kg × ${s['reps'] ?? '-'}',
                      ),
                    );
                  }),
              ],
            ),
          ),
        ),
        actions: [
          if (session['id'] is String)
            TextButton(
              onPressed: () async {
                final repo = ref.read(workoutRepositoryProvider);
                Navigator.pop(dialogContext);
                if (repo == null) return;
                await repo.deleteSession(session['id'] as String);
                ref.invalidate(progressBundleProvider);
                ref.invalidate(recentWorkoutSessionsProvider);
              },
              child: Text(
                strings.delete,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (sets.isNotEmpty)
            TextButton.icon(
              onPressed: () async {
                final repo = ref.read(workoutRepositoryProvider);
                Navigator.pop(dialogContext);
                if (repo == null) return;
                final seen = <String>{};
                final repeatExercises = <Map<String, dynamic>>[];
                for (final s in sets) {
                  final exId = s['exercise_id'] as String?;
                  final ex = s['exercises'] as Map<String, dynamic>?;
                  if (exId == null || !seen.add(exId)) continue;
                  repeatExercises.add({
                    'exercise_id': exId,
                    'sets': 3,
                    'reps_min': 8,
                    'reps_max': 12,
                    'rest_seconds': 90,
                    'exercises': ex ?? {'id': exId, 'name': 'Exercise'},
                  });
                }
                if (repeatExercises.isEmpty) return;
                final newSessionId = await repo.startSession();
                if (!context.mounted) return;
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WorkoutSessionPage(
                      sessionId: newSessionId,
                      dayTitle: planName,
                      exercises: repeatExercises,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.replay_rounded),
              label: Text(strings.isArabic ? 'تكرار الجلسة' : 'Repeat workout'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundleAsync = ref.watch(progressBundleProvider);
    final strings = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.progressInsightsTitle),
        actions: [
          IconButton(
            tooltip: strings.bodyMetrics,
            onPressed: () => context.push('/biometrics'),
            icon: const Icon(Icons.monitor_weight_outlined),
          ),
        ],
      ),
      body: bundleAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton.icon(
            onPressed: () => ref.invalidate(progressBundleProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
        data: (bundle) {
          final history = bundle.history;
          final summary = ProgressSummary.fromHistory(history);
          final adherence = ProgressSummary.adherenceFromHistory(history);
          final highlights = ProgressSummary.exerciseHighlights(
            bundle.exerciseSets,
          );
          final weightTrend = WeightTrendSummary.fromBiometrics(
            bundle.biometrics,
          );
          final streak = ProgressSummary.streakFromHistory(history);
          final muscleGroups = ProgressSummary.muscleGroupBreakdown(history);

          if (history.isEmpty && weightTrend.points.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(progressBundleProvider.future),
              child: FitForgePage(
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 100),
                    const Icon(
                      Icons.insights_outlined,
                      size: 64,
                      color: FitForgeColors.lime,
                    ),
                    const SizedBox(height: 16),
                    const Center(
                      child: Text(
                        'Complete a workout or log a body measurement to track progress.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        FilledButton(
                          onPressed: () => context.push('/workouts'),
                          child: const Text('Start workout'),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: () => context.push('/biometrics'),
                          child: const Text('Log weight'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.refresh(progressBundleProvider.future),
            child: FitForgePage(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  FitForgeSectionTitle(
                    title: strings.yourProgressTitle,
                    subtitle: strings.yourProgressSubtitle,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: strings.completedSessionsLabel,
                          value: '${summary.completedSessions}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          label: strings.last7DaysLabel,
                          value: strings.isArabic
                              ? '${adherence.sessionsLast7Days} جلسات'
                              : '${adherence.sessionsLast7Days} sessions',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _StatCard(
                          label: strings.totalVolumeLabel,
                          value:
                              '${summary.totalVolumeKg.toStringAsFixed(0)} ${strings.isArabic ? 'كغ' : 'kg'}',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StatCard(
                          label: strings.bestEst1RmLabel,
                          value:
                              '${summary.bestEstimated1RmKg.toStringAsFixed(1)} ${strings.isArabic ? 'كغ' : 'kg'}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _BodyTrendCard(
                    trend: weightTrend,
                    deltaLabel: _formatDelta(weightTrend.previousDeltaKg, 'kg'),
                    baselineLabel: _formatDelta(
                      weightTrend.baselineDeltaKg,
                      'kg',
                    ),
                    onAddMeasurement: () => context.push('/biometrics'),
                  ),
                  const SizedBox(height: 16),
                  _VolumeTrendCard(
                    volumes: adherence.sessionVolumesKg,
                    latestDeltaLabel: _formatDelta(
                      adherence.latestVolumeDeltaKg,
                      'kg',
                    ),
                  ),
                  const SizedBox(height: 16),
                  _ConsistencyHeatmapCard(streak: streak),
                  const SizedBox(height: 16),
                  _MonthlyCalendarCard(
                    trainedDays: ProgressSummary.monthlyTrainingDays(
                      history,
                      year: DateTime.now().year,
                      month: DateTime.now().month,
                    ),
                  ),
                  if (muscleGroups.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    _MuscleDistributionCard(groups: muscleGroups),
                  ],
                  if (highlights.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    FitForgeSectionTitle(
                      title: strings.exerciseHighlightsTitle,
                      subtitle: strings.isArabic
                          ? 'اضغط على أي تمرين لعرض رسم تطوّر 1RM.'
                          : 'Tap any lift to inspect 1RM progression.',
                    ),
                    const SizedBox(height: 12),
                    ...highlights
                        .take(5)
                        .map(
                          (item) => Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              onTap: () => _showExerciseChart(
                                context,
                                item,
                                bundle.exerciseSets,
                              ),
                              title: Text(
                                item.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                'Best ${item.bestWeightKg.toStringAsFixed(1)} kg • ${item.totalSets} sets',
                              ),
                              trailing: Text(
                                'Est. 1RM ${item.bestEstimated1RmKg.toStringAsFixed(1)} kg',
                                style: const TextStyle(
                                  color: FitForgeColors.lime,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                  ],
                  const SizedBox(height: 24),
                  FitForgeSectionTitle(
                    title: strings.workoutHistoryTitle,
                    subtitle: strings.isArabic
                        ? 'اضغط على الجلسة لعرض التفاصيل أو تكرارها.'
                        : 'Tap a session for details or to repeat.',
                  ),
                  const SizedBox(height: 10),
                  if (history.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(18),
                        child: Text('No workout sessions logged yet.'),
                      ),
                    )
                  else
                    ...history.map((session) {
                      final plan = session['workout_plans'];
                      final planName = plan is Map<String, dynamic>
                          ? plan['name'] as String?
                          : null;
                      final sets = session['workout_log_sets'];
                      final setCount = sets is List ? sets.length : 0;
                      final volume = ProgressSummary.sessionVolume(session);
                      final completed = session['completed_at'] != null;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          onTap: () =>
                              _showSessionDetail(context, ref, session),
                          leading: Icon(
                            completed ? Icons.check_circle : Icons.timelapse,
                            color: completed
                                ? FitForgeColors.mint
                                : FitForgeColors.lime,
                          ),
                          title: Text(planName ?? 'Workout session'),
                          subtitle: Text(
                            '${_formatDate(session['started_at'] as String?)} • $setCount sets • ${volume.toStringAsFixed(0)} kg',
                          ),
                          trailing: Text(completed ? 'Done' : 'Open'),
                        ),
                      );
                    }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _BodyTrendCard extends StatelessWidget {
  const _BodyTrendCard({
    required this.trend,
    required this.deltaLabel,
    required this.baselineLabel,
    required this.onAddMeasurement,
  });

  final WeightTrendSummary trend;
  final String deltaLabel;
  final String baselineLabel;
  final VoidCallback onAddMeasurement;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  strings.isArabic ? 'اتجاه وزن الجسم' : 'Body weight trend',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                TextButton.icon(
                  onPressed: onAddMeasurement,
                  icon: const Icon(Icons.add, size: 18),
                  label: Text(strings.isArabic ? 'تسجيل' : 'Log'),
                ),
              ],
            ),
            if (trend.points.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  strings.isArabic
                      ? 'لا توجد قياسات جسم مسجلة بعد.'
                      : 'No body measurements recorded yet.',
                  style: const TextStyle(color: FitForgeColors.muted),
                ),
              )
            else ...[
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${trend.latestWeightKg!.toStringAsFixed(1)} ${strings.isArabic ? 'كغ' : 'kg'}',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Chip(
                    label: Text(
                      '${strings.isArabic ? 'السابق' : 'Prev'}: $deltaLabel',
                    ),
                  ),
                  Chip(
                    label: Text(
                      '${strings.isArabic ? 'البداية' : 'Start'}: $baselineLabel',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 90,
                width: double.infinity,
                child: CustomPaint(
                  painter: _LineTrendPainter(
                    values: trend.points.map((p) => p.weightKg).toList(),
                    color: FitForgeColors.lime,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VolumeTrendCard extends StatelessWidget {
  const _VolumeTrendCard({
    required this.volumes,
    required this.latestDeltaLabel,
  });

  final List<double> volumes;
  final String latestDeltaLabel;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  strings.isArabic
                      ? 'اتجاه حجم الجلسات'
                      : 'Session volume trend',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${strings.isArabic ? 'آخر تغيير' : 'Last change'}: $latestDeltaLabel',
                  style: const TextStyle(color: FitForgeColors.muted),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (volumes.isEmpty)
              Text(
                strings.isArabic
                    ? 'أكمل جلسات التمرين لعرض الأعمدة.'
                    : 'Complete workouts to see session volume bars.',
                style: const TextStyle(color: FitForgeColors.muted),
              )
            else
              SizedBox(height: 84, child: _VolumeBarRow(volumes: volumes)),
          ],
        ),
      ),
    );
  }
}

class _VolumeBarRow extends StatelessWidget {
  const _VolumeBarRow({required this.volumes});
  final List<double> volumes;

  @override
  Widget build(BuildContext context) {
    final maxValue = volumes.fold<double>(1, math.max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: volumes.map((v) {
        final fraction = (v / maxValue).clamp(0.12, 1.0);
        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FractionallySizedBox(
              heightFactor: fraction,
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: BoxDecoration(
                  color: FitForgeColors.mint,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _LineTrendPainter extends CustomPainter {
  const _LineTrendPainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final dotPaint = Paint()..color = color;

    if (values.length == 1) {
      final center = Offset(size.width / 2, size.height / 2);
      canvas.drawCircle(center, 5, dotPaint);
      return;
    }

    final minVal = values.reduce(math.min);
    final maxVal = values.reduce(math.max);
    final span = (maxVal - minVal).abs() < 0.01 ? 1.0 : maxVal - minVal;

    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = (i / (values.length - 1)) * (size.width - 12) + 6;
      final normalized = (values[i] - minVal) / span;
      final y = size.height - 10 - normalized * (size.height - 20);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 4, dotPaint);
    }
    canvas.drawPath(path, linePaint);
  }

  @override
  bool shouldRepaint(covariant _LineTrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Text(
              value,
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsistencyHeatmapCard extends StatelessWidget {
  const _ConsistencyHeatmapCard({required this.streak});

  final WorkoutStreakMetrics streak;

  @override
  Widget build(BuildContext context) {
    final streakText = streak.consecutiveActiveWeeks == 1
        ? '1 week streak'
        : '${streak.consecutiveActiveWeeks} weeks streak';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '14-day consistency',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: FitForgeColors.surfaceStrong,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: FitForgeColors.lime.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: FitForgeColors.lime,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        streakText,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: FitForgeColors.lime,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: streak.last14DaysActivity
                  .map(
                    (active) => Expanded(
                      child: Container(
                        height: 22,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          color: active
                              ? FitForgeColors.lime
                              : FitForgeColors.surfaceStrong,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: active
                                ? FitForgeColors.lime
                                : FitForgeColors.outline,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            Text(
              '${streak.activeDaysLast14Days} active training days in the last 2 weeks',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: FitForgeColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _MuscleDistributionCard extends StatelessWidget {
  const _MuscleDistributionCard({required this.groups});

  final List<MuscleGroupVolume> groups;

  @override
  Widget build(BuildContext context) {
    final top = groups.take(6).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '30-day muscle distribution',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Sets logged by muscle group',
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: FitForgeColors.muted),
            ),
            const SizedBox(height: 14),
            ...top.map((group) {
              final ratio = (group.sharePct / 100).clamp(0.05, 1.0);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          group.muscleGroup,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${group.sets} sets • ${group.sharePct.toStringAsFixed(0)}%',
                          style: const TextStyle(
                            fontSize: 12,
                            color: FitForgeColors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    LinearProgressIndicator(
                      value: ratio,
                      color: FitForgeColors.mint,
                      backgroundColor: FitForgeColors.surfaceStrong,
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _MonthlyCalendarCard extends StatelessWidget {
  const _MonthlyCalendarCard({required this.trainedDays});

  final Set<int> trainedDays;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final strings = AppStrings.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  strings.monthlyCalendarTitle,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${trainedDays.length} / $daysInMonth',
                  style: const TextStyle(
                    color: FitForgeColors.lime,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(daysInMonth, (index) {
                final day = index + 1;
                final active = trainedDays.contains(day);
                return Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: active
                        ? FitForgeColors.lime
                        : FitForgeColors.surfaceStrong,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: active
                          ? FitForgeColors.lime
                          : FitForgeColors.outline,
                    ),
                  ),
                  child: Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: active ? Colors.black : FitForgeColors.muted,
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
