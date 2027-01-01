import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitforge/app/fitforge_theme.dart';
import 'package:fitforge/app/unit_converter.dart';
import 'package:fitforge/features/workouts/data/workout_repository.dart';
import 'package:fitforge/features/workouts/presentation/workouts_page.dart';

void main() {
  test('WorkoutValidator validates plan names, day titles, and set inputs', () {
    expect(WorkoutValidator.validatePlanName('  '), isNotNull);
    expect(WorkoutValidator.validatePlanName('Upper Lower'), isNull);
    expect(WorkoutValidator.validateDayTitle(''), isNotNull);
    expect(WorkoutValidator.validateDayTitle('Push A'), isNull);

    expect(
      () => WorkoutValidator.validateSetInput(setNumber: 0, reps: 10),
      throwsArgumentError,
    );
    expect(
      () => WorkoutValidator.validateSetInput(setNumber: 1),
      throwsArgumentError,
    );
    expect(
      () => WorkoutValidator.validateSetInput(setNumber: 1, reps: 0),
      throwsArgumentError,
    );
    expect(
      () => WorkoutValidator.validateSetInput(setNumber: 1, rir: 12),
      throwsArgumentError,
    );

    WorkoutValidator.validateSetInput(
      setNumber: 1,
      reps: 8,
      weightKg: 80,
      rir: 2,
    );
  });

  test(
    'WorkoutRepository enforces authentication on CRUD operations',
    () async {
      final client = SupabaseClient('https://example.supabase.co', 'test-key');
      final repo = WorkoutRepository(client);

      await expectLater(
        repo.createPlan(name: 'Push Pull Legs'),
        throwsA(isA<StateError>()),
      );
      await expectLater(repo.deletePlan('plan-id'), throwsA(isA<StateError>()));
      await expectLater(
        repo.addPlanDay(planId: 'plan-id', dayNumber: 1, title: 'Push'),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repo.logSet(
          workoutLogId: 'log-id',
          exerciseId: 'ex-id',
          setNumber: 1,
          reps: 10,
          weightKg: 50,
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  testWidgets('WorkoutSessionPage starts rest timer and adds extra sets', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [workoutRepositoryProvider.overrideWithValue(null)],
        child: MaterialApp(
          theme: FitForgeTheme.dark,
          home: const WorkoutSessionPage(
            sessionId: 'session-1',
            dayTitle: 'Full Body A',
            exercises: [
              {
                'exercise_id': 'ex-1',
                'sets': 2,
                'rest_seconds': 90,
                'exercises': {'name': 'Barbell Bench Press'},
              },
            ],
          ),
        ),
      ),
    );

    expect(find.text('Rest timer'), findsOneWidget);
    expect(find.text('Barbell Bench Press'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsNothing);

    await tester.tap(find.text('Add set'));
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.tap(find.text('60s'));
    await tester.pump();
    expect(find.text('Rest: 01:00'), findsOneWidget);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('Rest timer'), findsOneWidget);
  });

  test(
    'BarbellPlateCalculator computes symmetrical plate loads accurately',
    () {
      final load100 = BarbellPlateCalculator.calculate(targetKg: 100);
      expect(load100.platesPerSide, [25.0, 15.0]);
      expect(load100.achievableKg, 100.0);
      expect(load100.remainderKg, 0);

      final emptyBar = BarbellPlateCalculator.calculate(targetKg: 15);
      expect(emptyBar.platesPerSide, isEmpty);
      expect(emptyBar.achievableKg, 20.0);
    },
  );

  test(
    'WorkoutPrDetector builds snapshots, suggests overload, and catches PRs',
    () {
      final snapshots = WorkoutPrDetector.buildSnapshotsFromLogs(
        [
          {
            'completed_at': '2026-08-28T10:00:00Z',
            'workout_log_sets': [
              {
                'exercise_id': 'ex-1',
                'set_number': 2,
                'weight_kg': 80,
                'reps': 10,
                'rir': 2,
              },
              {
                'exercise_id': 'ex-1',
                'set_number': 1,
                'weight_kg': 80,
                'reps': 10,
                'rir': 2.5,
              },
            ],
          },
          {
            'completed_at': '2026-08-21T10:00:00Z',
            'workout_log_sets': [
              {
                'exercise_id': 'ex-1',
                'set_number': 1,
                'weight_kg': 75,
                'reps': 10,
                'rir': 2,
              },
            ],
          },
        ],
        {'ex-1'},
      );

      final ex1 = snapshots['ex-1']!;
      expect(ex1.lastSets.length, 2);
      expect(ex1.lastSets.first.setNumber, 1);
      expect(ex1.bestWeightKg, 80);
      expect(ex1.suggestedWeightKg(targetRepsMax: 10), closeTo(82.5, 0.01));

      expect(
        WorkoutPrDetector.isLivePr(baseline: ex1, weightKg: 82.5, reps: 8),
        isTrue,
      );

      final prs = WorkoutPrDetector.detectNewPrs(
        baselines: snapshots,
        exerciseNames: {'ex-1': 'Bench Press'},
        loggedByExercise: {
          'ex-1': [(weightKg: 85.0, reps: 10)],
        },
      );
      expect(prs.length, 1);
      expect(prs.first.isWeightPr, isTrue);
      expect(prs.first.is1RmPr, isTrue);
    },
  );

  testWidgets(
    'WorkoutSessionPage shows pinned notes, weight stepper, and plate calculator',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [workoutRepositoryProvider.overrideWithValue(null)],
          child: MaterialApp(
            theme: FitForgeTheme.dark,
            home: const WorkoutSessionPage(
              sessionId: 'session-1',
              dayTitle: 'Push A',
              exercises: [
                {
                  'exercise_id': 'ex-1',
                  'sets': 1,
                  'reps_min': 8,
                  'reps_max': 12,
                  'rest_seconds': 90,
                  'notes': 'Pause 1s on chest',
                  'exercises': {'name': 'Incline Press'},
                },
              ],
            ),
          ),
        ),
      );

      expect(find.text('Pause 1s on chest'), findsOneWidget);
      expect(find.text('Target: 8–12 reps'), findsOneWidget);

      await tester.tap(find.text('+2.5 kg'));
      await tester.pump();
      expect(find.text('2.5'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.calculate_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Barbell plate calculator'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
    },
  );

  test(
    'SmartWorkoutGenerator filters equipment, avoids fatigue, and diversifies muscles',
    () {
      final catalog = [
        {
          'id': '1',
          'name': 'Bench Press',
          'muscle_group': 'chest',
          'equipment': 'barbell',
        },
        {
          'id': '2',
          'name': 'Dumbbell Fly',
          'muscle_group': 'chest',
          'equipment': 'dumbbell',
        },
        {
          'id': '3',
          'name': 'Lat Pulldown',
          'muscle_group': 'upper_back',
          'equipment': 'cable',
        },
        {
          'id': '4',
          'name': 'Goblet Squat',
          'muscle_group': 'legs',
          'equipment': 'dumbbell',
        },
        {
          'id': '5',
          'name': 'Lateral Raise',
          'muscle_group': 'shoulders',
          'equipment': 'dumbbell',
        },
      ];

      final dumbbellOnly = SmartWorkoutGenerator.generateSessionExercises(
        catalog: catalog,
        equipmentFilter: 'dumbbell',
        fatiguedMuscles: {'chest'},
        maxExercises: 2,
      );
      expect(dumbbellOnly.length, 2);
      expect(
        dumbbellOnly.every(
          (e) => (e['exercises'] as Map)['equipment'] == 'dumbbell',
        ),
        isTrue,
      );
      expect(
        dumbbellOnly.any(
          (e) => (e['exercises'] as Map)['muscle_group'] == 'chest',
        ),
        isFalse,
      );
    },
  );

  test('WorkoutRepository enforces auth on createCustomExercise', () async {
    final client = SupabaseClient('https://example.supabase.co', 'test-key');
    final repo = WorkoutRepository(client);
    await expectLater(
      repo.createCustomExercise(
        name: 'Landmine Press',
        muscleGroup: 'chest',
        equipment: 'barbell',
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('UnitConverter converts kg/lb and cm/in cleanly', () {
    expect(UnitConverter.kgToDisplay(100, 'metric'), 100);
    expect(UnitConverter.kgToDisplay(100, 'imperial'), closeTo(220.46, 0.05));
    expect(UnitConverter.displayToKg(220.46, 'imperial'), closeTo(100, 0.05));
    expect(UnitConverter.cmToDisplay(178, 'imperial'), closeTo(70.08, 0.05));
    expect(UnitConverter.weightUnit('imperial', arabic: true), 'رطل');
  });

  test('WorkoutCsvImporter parses FitForge/Strong/Hevy CSV rows accurately', () {
    const sample =
        'exercise,set_number,weight_kg,reps,rir\n"Barbell Bench Press",1,80,8,2\nSquat,2,100,5,\n';
    final rows = WorkoutCsvImporter.parseCsv(sample);
    expect(rows.length, 2);
    expect(rows.first.exerciseName, 'Barbell Bench Press');
    expect(rows.first.weightKg, 80);
    expect(rows.first.reps, 8);
    expect(rows[1].exerciseName, 'Squat');
    expect(rows[1].setNumber, 2);
  });
}
