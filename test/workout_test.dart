import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitforge/app/fitforge_theme.dart';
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
}
