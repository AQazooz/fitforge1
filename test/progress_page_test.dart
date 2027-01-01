import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitforge/app/fitforge_theme.dart';
import 'package:fitforge/features/workouts/data/progress_repository.dart';
import 'package:fitforge/features/workouts/presentation/progress_page.dart';

void main() {
  test(
    'ProgressSummary computes exercise highlights and adherence metrics',
    () {
      final now = DateTime.utc(2026, 8, 28, 12);
      final history = [
        {
          'completed_at': '2026-08-27T10:00:00Z',
          'workout_log_sets': [
            {'reps': 8, 'weight_kg': 100},
            {'reps': 8, 'weight_kg': 100},
          ],
        },
        {
          'completed_at': '2026-08-15T10:00:00Z',
          'workout_log_sets': [
            {'reps': 10, 'weight_kg': 70},
          ],
        },
      ];

      final adherence = ProgressSummary.adherenceFromHistory(history, now: now);
      expect(adherence.sessionsLast7Days, 1);
      expect(adherence.sessionsLast30Days, 2);
      expect(adherence.latestVolumeDeltaKg, closeTo(900, 0.01));

      final highlights = ProgressSummary.exerciseHighlights([
        {
          'reps': 5,
          'weight_kg': 100,
          'exercises': {'name': 'Barbell Squat'},
        },
        {
          'reps': 8,
          'weight_kg': 80,
          'exercises': {'name': 'Barbell Bench Press'},
        },
      ]);
      expect(highlights.length, 2);
      expect(highlights.first.name, 'Barbell Squat');
      expect(highlights.first.bestWeightKg, 100);
      expect(highlights.first.bestEstimated1RmKg, closeTo(116.67, 0.05));
    },
  );

  test('WeightTrendSummary orders chronologically and computes deltas', () {
    final trend = WeightTrendSummary.fromBiometrics([
      {'measured_at': '2026-08-28T08:00:00Z', 'weight_kg': 78.5},
      {'measured_at': '2026-08-01T08:00:00Z', 'weight_kg': 80.0},
      {'measured_at': '2026-08-15T08:00:00Z', 'weight_kg': 79.0},
    ]);

    expect(trend.latestWeightKg, 78.5);
    expect(trend.previousDeltaKg, closeTo(-0.5, 0.01));
    expect(trend.baselineDeltaKg, closeTo(-1.5, 0.01));
  });

  testWidgets('ProgressPage renders empty state and populated charts', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('empty'),
        overrides: [
          progressBundleProvider.overrideWith(
            (_) async => const ProgressBundle(
              history: [],
              exerciseSets: [],
              biometrics: [],
            ),
          ),
        ],
        child: MaterialApp(
          theme: FitForgeTheme.dark,
          home: const ProgressPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Complete a workout or log a body measurement to track progress.',
      ),
      findsOneWidget,
    );

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('populated'),
        overrides: [
          progressBundleProvider.overrideWith(
            (_) async => const ProgressBundle(
              history: [
                {
                  'id': 's1',
                  'started_at': '2026-08-28T09:00:00Z',
                  'completed_at': '2026-08-28T10:00:00Z',
                  'workout_plans': {'name': 'FitForge Starter'},
                  'workout_log_sets': [
                    {'reps': 10, 'weight_kg': 60},
                  ],
                },
              ],
              exerciseSets: [
                {
                  'reps': 10,
                  'weight_kg': 60,
                  'exercises': {'name': 'Barbell Bench Press'},
                },
              ],
              biometrics: [
                {'measured_at': '2026-08-28T08:00:00Z', 'weight_kg': 78.0},
                {'measured_at': '2026-08-21T08:00:00Z', 'weight_kg': 79.0},
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: FitForgeTheme.dark,
          home: const ProgressPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Body weight trend'), findsOneWidget);
    expect(find.text('78.0 kg'), findsOneWidget);
    expect(find.text('14-day consistency'), findsOneWidget);
    expect(find.text('Exercise highlights'), findsOneWidget);
    expect(find.text('Barbell Bench Press'), findsOneWidget);
  });

  test(
    'ProgressSummary computes 30-day muscle breakdown and weekly streak',
    () {
      final now = DateTime(2026, 8, 28, 12); // Friday
      final history = [
        {
          'completed_at': DateTime(2026, 8, 28, 10).toUtc().toIso8601String(),
          'workout_log_sets': [
            {
              'reps': 10,
              'weight_kg': 80,
              'exercises': {'name': 'Bench Press', 'muscle_group': 'chest'},
            },
            {
              'reps': 10,
              'weight_kg': 80,
              'exercises': {'name': 'Bench Press', 'muscle_group': 'chest'},
            },
            {
              'reps': 12,
              'weight_kg': 50,
              'exercises': {
                'name': 'Barbell Row',
                'muscle_group': 'upper_back',
              },
            },
          ],
        },
        {
          'completed_at': DateTime(2026, 8, 20, 10).toUtc().toIso8601String(),
          'workout_log_sets': [
            {
              'reps': 8,
              'weight_kg': 100,
              'exercises': {'name': 'Squat', 'muscle_group': 'legs'},
            },
          ],
        },
      ];

      final muscles = ProgressSummary.muscleGroupBreakdown(
        history,
        now: now.toUtc(),
      );
      expect(muscles.length, 3);
      expect(muscles.first.muscleGroup, 'Chest');
      expect(muscles.first.sets, 2);
      expect(muscles.first.sharePct, closeTo(50, 0.1));

      final streak = ProgressSummary.streakFromHistory(history, now: now);
      expect(streak.consecutiveActiveWeeks, 2);
      expect(streak.activeDaysLast14Days, 2);
      expect(streak.last14DaysActivity.length, 14);
      expect(streak.last14DaysActivity.last, isTrue);

      final cal = ProgressSummary.monthlyTrainingDays(
        history,
        year: 2026,
        month: 8,
      );
      expect(cal, containsAll([20, 28]));

      final series = ProgressSummary.exercise1RmSeries([
        {
          'reps': 10,
          'weight_kg': 60,
          'exercises': {'name': 'Bench Press'},
          'workout_logs': {'completed_at': '2026-08-20T10:00:00Z'},
        },
        {
          'reps': 8,
          'weight_kg': 80,
          'exercises': {'name': 'Bench Press'},
          'workout_logs': {'completed_at': '2026-08-28T10:00:00Z'},
        },
      ], 'Bench Press');
      expect(series.length, 2);
      expect(series.last, greaterThan(series.first));

      final csv = ProgressSummary.workoutsToCsv(history);
      expect(
        csv,
        contains('date,plan,exercise,set_number,weight_kg,reps,rir,set_type'),
      );
      expect(csv, contains('Bench Press'));
    },
  );
}
