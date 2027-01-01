import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WorkoutValidator {
  const WorkoutValidator._();

  static const allowedSetTypes = {'warmup', 'working', 'drop', 'failure'};

  static const allowedGoals = {
    'muscle_gain',
    'fat_loss',
    'recomposition',
    'maintenance',
    'performance',
  };

  static String? validatePlanName(String? value) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) return 'Enter a plan name';
    if (clean.length > 80) return 'Plan name must be 80 characters or fewer';
    return null;
  }

  static String? validateDayTitle(String? value) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) return 'Enter a day title';
    if (clean.length > 80) return 'Title must be 80 characters or fewer';
    return null;
  }

  static void validateSetInput({
    required int setNumber,
    int? reps,
    double? weightKg,
    double? rir,
    int? durationSeconds,
    String? notes,
  }) {
    if (setNumber < 1) {
      throw ArgumentError.value(setNumber, 'setNumber', 'must be at least 1');
    }
    if (reps != null && (reps < 1 || reps > 1000)) {
      throw ArgumentError.value(reps, 'reps', 'must be between 1 and 1000');
    }
    if (weightKg != null &&
        (!weightKg.isFinite || weightKg < 0 || weightKg > 1000)) {
      throw ArgumentError.value(
        weightKg,
        'weightKg',
        'must be between 0 and 1000 kg',
      );
    }
    if (rir != null && (!rir.isFinite || rir < 0 || rir > 10)) {
      throw ArgumentError.value(rir, 'rir', 'must be between 0 and 10');
    }
    if (durationSeconds != null &&
        (durationSeconds < 0 || durationSeconds > 86400)) {
      throw ArgumentError.value(
        durationSeconds,
        'durationSeconds',
        'must be between 0 and 86400',
      );
    }
    if (reps == null &&
        weightKg == null &&
        rir == null &&
        durationSeconds == null &&
        (notes == null || notes.trim().isEmpty)) {
      throw ArgumentError(
        'A workout set must contain at least one logged value.',
      );
    }
  }
}

class PreviousSetPerformance {
  const PreviousSetPerformance({
    required this.setNumber,
    this.weightKg,
    this.reps,
    this.rir,
  });

  final int setNumber;
  final double? weightKg;
  final int? reps;
  final double? rir;

  String formatCompact() {
    final w = weightKg == null
        ? '-'
        : (weightKg! % 1 == 0
              ? weightKg!.toStringAsFixed(0)
              : weightKg!.toStringAsFixed(1));
    final r = reps == null ? '-' : '$reps';
    return '$w kg × $r';
  }
}

class ExerciseHistorySnapshot {
  const ExerciseHistorySnapshot({
    required this.lastSets,
    required this.bestWeightKg,
    required this.bestEstimated1RmKg,
  });

  final List<PreviousSetPerformance> lastSets;
  final double bestWeightKg;
  final double bestEstimated1RmKg;

  /// Suggests next working weight using double-progression cues from last session.
  double? suggestedWeightKg({int? targetRepsMax}) {
    if (lastSets.isEmpty) return null;
    double? topWeight;
    int? repsAtTop;
    double? rirAtTop;
    for (final set in lastSets) {
      final w = set.weightKg;
      if (w == null || w <= 0) continue;
      if (topWeight == null || w > topWeight) {
        topWeight = w;
        repsAtTop = set.reps;
        rirAtTop = set.rir;
      }
    }
    if (topWeight == null) return null;
    final hitRepCap =
        targetRepsMax != null &&
        repsAtTop != null &&
        repsAtTop >= targetRepsMax;
    final easyRir = rirAtTop != null && rirAtTop >= 2.5;
    if (hitRepCap || easyRir) {
      return topWeight + 2.5;
    }
    return topWeight;
  }
}

class WorkoutPrHit {
  const WorkoutPrHit({
    required this.exerciseId,
    required this.exerciseName,
    required this.weightKg,
    required this.reps,
    required this.estimated1RmKg,
    required this.isWeightPr,
    required this.is1RmPr,
  });

  final String exerciseId;
  final String exerciseName;
  final double weightKg;
  final int reps;
  final double estimated1RmKg;
  final bool isWeightPr;
  final bool is1RmPr;
}

class WorkoutPrDetector {
  const WorkoutPrDetector._();

  static double estimate1Rm({required double weightKg, required int reps}) {
    if (weightKg <= 0 || reps <= 0) return 0;
    return reps == 1 ? weightKg : weightKg * (1 + reps / 30);
  }

  static bool isLivePr({
    required ExerciseHistorySnapshot? baseline,
    required double? weightKg,
    required int? reps,
  }) {
    if (baseline == null || weightKg == null || weightKg <= 0) return false;
    final hasHistory =
        baseline.bestWeightKg > 0 || baseline.bestEstimated1RmKg > 0;
    if (!hasHistory) return false;
    final isWeightBeat =
        baseline.bestWeightKg > 0 && weightKg > baseline.bestWeightKg + 0.01;
    final est = (reps != null && reps > 0)
        ? estimate1Rm(weightKg: weightKg, reps: reps)
        : 0.0;
    final is1RmBeat =
        baseline.bestEstimated1RmKg > 0 &&
        est > baseline.bestEstimated1RmKg + 0.25;
    return isWeightBeat || is1RmBeat;
  }

  static Map<String, ExerciseHistorySnapshot> buildSnapshotsFromLogs(
    List<Map<String, dynamic>> completedLogsDesc,
    Set<String> targetExerciseIds,
  ) {
    final lastSetsByExercise = <String, List<PreviousSetPerformance>>{};
    final bestWeightByExercise = <String, double>{};
    final best1RmByExercise = <String, double>{};

    for (final log in completedLogsDesc) {
      final rawSets = log['workout_log_sets'];
      if (rawSets is! List) continue;
      final sessionGrouped = <String, List<PreviousSetPerformance>>{};

      for (final raw in rawSets) {
        if (raw is! Map<String, dynamic>) continue;
        final exId = raw['exercise_id'] as String?;
        if (exId == null || !targetExerciseIds.contains(exId)) continue;
        final setNumber = (raw['set_number'] as num?)?.toInt() ?? 1;
        final reps = (raw['reps'] as num?)?.toInt();
        final weight = (raw['weight_kg'] as num?)?.toDouble();
        final rir = (raw['rir'] as num?)?.toDouble();

        sessionGrouped
            .putIfAbsent(exId, () => [])
            .add(
              PreviousSetPerformance(
                setNumber: setNumber,
                weightKg: weight,
                reps: reps,
                rir: rir,
              ),
            );

        if (weight != null && weight > 0) {
          final currentBestW = bestWeightByExercise[exId] ?? 0;
          if (weight > currentBestW) bestWeightByExercise[exId] = weight;
          if (reps != null && reps > 0) {
            final est = estimate1Rm(weightKg: weight, reps: reps);
            final currentBest1Rm = best1RmByExercise[exId] ?? 0;
            if (est > currentBest1Rm) best1RmByExercise[exId] = est;
          }
        }
      }

      for (final entry in sessionGrouped.entries) {
        if (!lastSetsByExercise.containsKey(entry.key)) {
          final sorted = List<PreviousSetPerformance>.from(entry.value)
            ..sort((a, b) => a.setNumber.compareTo(b.setNumber));
          lastSetsByExercise[entry.key] = sorted;
        }
      }
    }

    return {
      for (final exId in targetExerciseIds)
        if (lastSetsByExercise.containsKey(exId) ||
            bestWeightByExercise.containsKey(exId))
          exId: ExerciseHistorySnapshot(
            lastSets: lastSetsByExercise[exId] ?? const [],
            bestWeightKg: bestWeightByExercise[exId] ?? 0,
            bestEstimated1RmKg: best1RmByExercise[exId] ?? 0,
          ),
    };
  }

  static List<WorkoutPrHit> detectNewPrs({
    required Map<String, ExerciseHistorySnapshot> baselines,
    required Map<String, String> exerciseNames,
    required Map<String, List<({double? weightKg, int? reps})>>
    loggedByExercise,
  }) {
    final hits = <WorkoutPrHit>[];
    for (final entry in loggedByExercise.entries) {
      final exId = entry.key;
      final baseline = baselines[exId];
      if (baseline == null ||
          (baseline.bestWeightKg <= 0 && baseline.bestEstimated1RmKg <= 0)) {
        continue;
      }

      double bestWeight = 0;
      int bestWeightReps = 0;
      double bestEst = 0;
      double estWeight = 0;
      int estReps = 0;

      for (final set in entry.value) {
        final w = set.weightKg;
        final r = set.reps;
        if (w == null || w <= 0) continue;
        if (w > bestWeight) {
          bestWeight = w;
          bestWeightReps = r ?? 1;
        }
        if (r != null && r > 0) {
          final est = estimate1Rm(weightKg: w, reps: r);
          if (est > bestEst) {
            bestEst = est;
            estWeight = w;
            estReps = r;
          }
        }
      }

      final isWeightPr =
          baseline.bestWeightKg > 0 &&
          bestWeight > baseline.bestWeightKg + 0.01;
      final is1RmPr =
          baseline.bestEstimated1RmKg > 0 &&
          bestEst > baseline.bestEstimated1RmKg + 0.25;

      if (isWeightPr || is1RmPr) {
        hits.add(
          WorkoutPrHit(
            exerciseId: exId,
            exerciseName: exerciseNames[exId] ?? 'Exercise',
            weightKg: is1RmPr ? estWeight : bestWeight,
            reps: is1RmPr ? estReps : bestWeightReps,
            estimated1RmKg: bestEst,
            isWeightPr: isWeightPr,
            is1RmPr: is1RmPr,
          ),
        );
      }
    }
    return hits;
  }
}

class PlateBreakdown {
  const PlateBreakdown({
    required this.targetKg,
    required this.barKg,
    required this.platesPerSide,
    required this.achievableKg,
    required this.remainderKg,
  });

  final double targetKg;
  final double barKg;
  final List<double> platesPerSide;
  final double achievableKg;
  final double remainderKg;
}

class BarbellPlateCalculator {
  const BarbellPlateCalculator._();

  static const defaultPlatesKg = [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25];

  static PlateBreakdown calculate({
    required double targetKg,
    double barKg = 20.0,
    List<double> availablePlatesKg = defaultPlatesKg,
  }) {
    if (!targetKg.isFinite || targetKg <= barKg) {
      return PlateBreakdown(
        targetKg: targetKg,
        barKg: barKg,
        platesPerSide: const [],
        achievableKg: barKg,
        remainderKg: 0,
      );
    }

    var remainingPerSide = (targetKg - barKg) / 2;
    final plates = List<double>.from(availablePlatesKg)
      ..sort((a, b) => b.compareTo(a));
    final chosen = <double>[];

    for (final plate in plates) {
      if (plate <= 0) continue;
      while (remainingPerSide + 1e-6 >= plate) {
        chosen.add(plate);
        remainingPerSide -= plate;
      }
    }

    final loadedPerSide = chosen.fold<double>(0, (sum, p) => sum + p);
    final achievable = barKg + loadedPerSide * 2;
    final remainder = (targetKg - achievable).abs();
    return PlateBreakdown(
      targetKg: targetKg,
      barKg: barKg,
      platesPerSide: chosen,
      achievableKg: achievable,
      remainderKg: remainder < 0.01 ? 0 : remainder,
    );
  }
}

class WorkoutRepository {
  WorkoutRepository(this._client);

  final SupabaseClient _client;

  String _currentUserId() {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('No authenticated user.');
    return userId;
  }

  Future<String> ensureStarterPlan() async {
    final result = await _client.rpc('create_starter_workout_plan');
    if (result is! String || result.isEmpty) {
      throw StateError('Starter workout plan was not created.');
    }
    return result;
  }

  Future<List<Map<String, dynamic>>> getPlans() async {
    final userId = _currentUserId();
    return List<Map<String, dynamic>>.from(
      await _client
          .from('workout_plans')
          .select('id, name, description, goal, days_per_week, is_active')
          .eq('user_id', userId)
          .eq('is_active', true)
          .order('created_at', ascending: false),
    );
  }

  Future<String> createPlan({
    required String name,
    String? description,
    String goal = 'muscle_gain',
    int daysPerWeek = 3,
  }) async {
    final userId = _currentUserId();
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Plan name is required.');
    if (!WorkoutValidator.allowedGoals.contains(goal)) {
      throw ArgumentError.value(goal, 'goal', 'invalid goal');
    }
    if (daysPerWeek < 1 || daysPerWeek > 7) {
      throw ArgumentError.value(
        daysPerWeek,
        'daysPerWeek',
        'must be between 1 and 7',
      );
    }
    final cleanDesc = description?.trim();
    final row = await _client
        .from('workout_plans')
        .insert({
          'user_id': userId,
          'name': cleanName,
          'description': (cleanDesc == null || cleanDesc.isEmpty)
              ? null
              : cleanDesc,
          'goal': goal,
          'days_per_week': daysPerWeek,
          'is_active': true,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> updatePlan({
    required String planId,
    required String name,
    String? description,
    required String goal,
    required int daysPerWeek,
  }) async {
    final userId = _currentUserId();
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Plan name is required.');
    if (!WorkoutValidator.allowedGoals.contains(goal)) {
      throw ArgumentError.value(goal, 'goal', 'invalid goal');
    }
    if (daysPerWeek < 1 || daysPerWeek > 7) {
      throw ArgumentError.value(
        daysPerWeek,
        'daysPerWeek',
        'must be between 1 and 7',
      );
    }
    final cleanDesc = description?.trim();
    final row = await _client
        .from('workout_plans')
        .update({
          'name': cleanName,
          'description': (cleanDesc == null || cleanDesc.isEmpty)
              ? null
              : cleanDesc,
          'goal': goal,
          'days_per_week': daysPerWeek,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('id', planId)
        .eq('user_id', userId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Workout plan was not found.');
    }
  }

  Future<void> deletePlan(String planId) async {
    final userId = _currentUserId();
    final row = await _client
        .from('workout_plans')
        .delete()
        .eq('id', planId)
        .eq('user_id', userId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Workout plan was not found.');
    }
  }

  Future<List<Map<String, dynamic>>> getPlanDays(String planId) async {
    return List<Map<String, dynamic>>.from(
      await _client
          .from('workout_plan_days')
          .select('id, day_number, title, notes')
          .eq('plan_id', planId)
          .order('day_number'),
    );
  }

  Future<String> addPlanDay({
    required String planId,
    required int dayNumber,
    required String title,
    String? notes,
  }) async {
    _currentUserId();
    if (dayNumber < 1 || dayNumber > 7) {
      throw ArgumentError.value(dayNumber, 'dayNumber', 'must be 1..7');
    }
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) throw ArgumentError('Day title is required.');
    final cleanNotes = notes?.trim();

    final row = await _client
        .from('workout_plan_days')
        .insert({
          'plan_id': planId,
          'day_number': dayNumber,
          'title': cleanTitle,
          'notes': (cleanNotes == null || cleanNotes.isEmpty)
              ? null
              : cleanNotes,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> deletePlanDay(String dayId) async {
    _currentUserId();
    final row = await _client
        .from('workout_plan_days')
        .delete()
        .eq('id', dayId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Workout day was not found.');
    }
  }

  Future<List<Map<String, dynamic>>> getExerciseCatalog() async {
    _currentUserId();
    return List<Map<String, dynamic>>.from(
      await _client
          .from('exercises')
          .select('id, name, muscle_group, equipment, instructions')
          .eq('is_active', true)
          .order('name'),
    );
  }

  Future<List<Map<String, dynamic>>> getDayExercises(String dayId) async {
    return List<Map<String, dynamic>>.from(
      await _client
          .from('workout_plan_exercises')
          .select(
            'id, exercise_id, sort_order, sets, reps_min, reps_max, rest_seconds, target_rir, notes, exercises(id, name, muscle_group, equipment, instructions)',
          )
          .eq('plan_day_id', dayId)
          .order('sort_order'),
    );
  }

  Future<void> addExerciseToDay({
    required String planDayId,
    required String exerciseId,
    required int sortOrder,
    int sets = 3,
    int repsMin = 8,
    int repsMax = 12,
    int restSeconds = 90,
    double targetRir = 2,
    String? notes,
  }) async {
    _currentUserId();
    if (sortOrder < 1) {
      throw ArgumentError.value(sortOrder, 'sortOrder', 'must be >= 1');
    }
    if (sets < 1 || sets > 20) {
      throw ArgumentError.value(sets, 'sets', 'must be 1..20');
    }
    if (repsMin < 1 || repsMax < repsMin) {
      throw ArgumentError('Max reps must be >= min reps.');
    }
    if (restSeconds < 0 || restSeconds > 600) {
      throw ArgumentError.value(restSeconds, 'restSeconds', 'must be 0..600');
    }
    final cleanNotes = notes?.trim();

    await _client.from('workout_plan_exercises').insert({
      'plan_day_id': planDayId,
      'exercise_id': exerciseId,
      'sort_order': sortOrder,
      'sets': sets,
      'reps_min': repsMin,
      'reps_max': repsMax,
      'rest_seconds': restSeconds,
      'target_rir': targetRir,
      'notes': (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
    });
  }

  Future<void> removeExerciseFromDay(String planExerciseId) async {
    _currentUserId();
    final row = await _client
        .from('workout_plan_exercises')
        .delete()
        .eq('id', planExerciseId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Plan exercise was not found.');
    }
  }

  Future<void> updatePlanExerciseNotes({
    required String planExerciseId,
    String? notes,
  }) async {
    _currentUserId();
    final cleanNotes = notes?.trim();
    final row = await _client
        .from('workout_plan_exercises')
        .update({
          'notes': (cleanNotes == null || cleanNotes.isEmpty)
              ? null
              : cleanNotes,
        })
        .eq('id', planExerciseId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Plan exercise was not found.');
    }
  }

  Future<void> updatePlanExercise({
    required String planExerciseId,
    required int sets,
    required int repsMin,
    required int repsMax,
    required int restSeconds,
    String? notes,
  }) async {
    _currentUserId();
    if (sets < 1 || sets > 20) {
      throw ArgumentError.value(sets, 'sets', 'must be 1..20');
    }
    if (repsMin < 1 || repsMax < repsMin) {
      throw ArgumentError('Max reps must be >= min reps.');
    }
    if (restSeconds < 0 || restSeconds > 600) {
      throw ArgumentError.value(restSeconds, 'restSeconds', 'must be 0..600');
    }
    final cleanNotes = notes?.trim();
    final row = await _client
        .from('workout_plan_exercises')
        .update({
          'sets': sets,
          'reps_min': repsMin,
          'reps_max': repsMax,
          'rest_seconds': restSeconds,
          'notes': (cleanNotes == null || cleanNotes.isEmpty)
              ? null
              : cleanNotes,
        })
        .eq('id', planExerciseId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Plan exercise was not found.');
    }
  }

  Future<void> swapPlanExercisesOrder({
    required String firstId,
    required int firstOrder,
    required String secondId,
    required int secondOrder,
  }) async {
    _currentUserId();
    await _client
        .from('workout_plan_exercises')
        .update({'sort_order': secondOrder})
        .eq('id', firstId);
    await _client
        .from('workout_plan_exercises')
        .update({'sort_order': firstOrder})
        .eq('id', secondId);
  }

  Future<Map<String, ExerciseHistorySnapshot>> getLastPerformanceForExercises(
    List<String> exerciseIds,
  ) async {
    final userId = _currentUserId();
    final targetIds = exerciseIds.toSet();
    if (targetIds.isEmpty) return const {};

    final rows = await _client
        .from('workout_logs')
        .select(
          'id, completed_at, workout_log_sets(exercise_id, set_number, reps, weight_kg, rir)',
        )
        .eq('user_id', userId)
        .not('completed_at', 'is', null)
        .order('completed_at', ascending: false)
        .limit(25);

    return WorkoutPrDetector.buildSnapshotsFromLogs(
      List<Map<String, dynamic>>.from(rows),
      targetIds,
    );
  }

  Future<String> createCustomExercise({
    required String name,
    required String muscleGroup,
    required String equipment,
    String? instructions,
  }) async {
    final userId = _currentUserId();
    final cleanName = name.trim();
    if (cleanName.isEmpty) throw ArgumentError('Exercise name is required.');
    final cleanMuscle = muscleGroup.trim().toLowerCase();
    final cleanEquip = equipment.trim().toLowerCase();
    final cleanNotes = instructions?.trim();
    final row = await _client
        .from('exercises')
        .insert({
          'name': cleanName,
          'muscle_group': cleanMuscle.isEmpty ? 'full_body' : cleanMuscle,
          'equipment': cleanEquip.isEmpty ? 'bodyweight' : cleanEquip,
          'instructions': (cleanNotes == null || cleanNotes.isEmpty)
              ? null
              : cleanNotes,
          'is_active': true,
          'created_by': userId,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<List<Map<String, dynamic>>> getRecentSessions({int limit = 10}) async {
    final userId = _currentUserId();
    return List<Map<String, dynamic>>.from(
      await _client
          .from('workout_logs')
          .select(
            'id, plan_id, started_at, completed_at, duration_seconds, notes, workout_plans(name)',
          )
          .eq('user_id', userId)
          .order('started_at', ascending: false)
          .limit(limit),
    );
  }

  Future<String> startSession({String? planId}) async {
    final userId = _currentUserId();
    final values = <String, dynamic>{'user_id': userId};
    if (planId != null) values['plan_id'] = planId;

    final row = await _client
        .from('workout_logs')
        .insert(values)
        .select('id')
        .single();
    return row['id'] as String;
  }

  Future<void> logSet({
    required String workoutLogId,
    required String exerciseId,
    required int setNumber,
    int? reps,
    double? weightKg,
    double? rir,
    int? durationSeconds,
    String? notes,
    String setType = 'working',
    String? supersetGroup,
  }) async {
    _currentUserId();
    final normalizedType = WorkoutValidator.allowedSetTypes.contains(setType)
        ? setType
        : 'working';
    final cleanSuperset = supersetGroup?.trim();
    WorkoutValidator.validateSetInput(
      setNumber: setNumber,
      reps: reps,
      weightKg: weightKg,
      rir: rir,
      durationSeconds: durationSeconds,
      notes: notes,
    );
    final row = await _client
        .from('workout_log_sets')
        .insert({
          'workout_log_id': workoutLogId,
          'exercise_id': exerciseId,
          'set_number': setNumber,
          'reps': reps,
          'weight_kg': weightKg,
          'rir': rir,
          'duration_seconds': durationSeconds,
          'notes': notes?.trim(),
          'set_type': normalizedType,
          'superset_group': (cleanSuperset == null || cleanSuperset.isEmpty)
              ? null
              : cleanSuperset,
        })
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Workout set was not saved.');
    }
  }

  Future<void> completeSession(
    String workoutLogId, {
    String? notes,
    int? durationSeconds,
  }) async {
    final userId = _currentUserId();
    final cleanNotes = notes?.trim();
    final values = <String, dynamic>{
      'completed_at': DateTime.now().toUtc().toIso8601String(),
      'notes': (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
    };
    if (durationSeconds != null && durationSeconds >= 0) {
      values['duration_seconds'] = durationSeconds;
    }
    final row = await _client
        .from('workout_logs')
        .update(values)
        .eq('id', workoutLogId)
        .eq('user_id', userId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Workout session was not found.');
    }
  }

  Future<void> deleteSession(String workoutLogId) async {
    final userId = _currentUserId();
    final row = await _client
        .from('workout_logs')
        .delete()
        .eq('id', workoutLogId)
        .eq('user_id', userId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Workout session was not found.');
    }
  }
}

class SmartWorkoutGenerator {
  const SmartWorkoutGenerator._();

  static List<Map<String, dynamic>> generateSessionExercises({
    required List<Map<String, dynamic>> catalog,
    String equipmentFilter = 'all',
    String focus = 'balanced',
    Set<String> fatiguedMuscles = const {},
    int maxExercises = 5,
  }) {
    final filtered = catalog.where((ex) {
      if (equipmentFilter != 'all') {
        final eq = '${ex['equipment'] ?? ''}'.toLowerCase();
        if (eq != equipmentFilter.toLowerCase()) return false;
      }
      if (focus != 'balanced') {
        final muscle = '${ex['muscle_group'] ?? ''}'.toLowerCase();
        if (focus == 'upper' &&
            !{'chest', 'upper_back', 'shoulders', 'arms'}.contains(muscle)) {
          return false;
        }
        if (focus == 'lower' &&
            !{
              'legs',
              'quadriceps',
              'hamstrings',
              'glutes',
              'calves',
              'core',
            }.contains(muscle)) {
          return false;
        }
        if (focus == 'push' &&
            !{'chest', 'shoulders', 'arms'}.contains(muscle)) {
          return false;
        }
        if (focus == 'pull' &&
            !{'upper_back', 'arms', 'core'}.contains(muscle)) {
          return false;
        }
      }
      return true;
    }).toList();

    final nonFatigued = filtered
        .where(
          (ex) => !fatiguedMuscles.contains(
            '${ex['muscle_group'] ?? ''}'.toLowerCase(),
          ),
        )
        .toList();
    final pool = nonFatigued.length >= 2 ? nonFatigued : filtered;

    // Diversify muscle groups first before repeating the same muscle.
    final picked = <Map<String, dynamic>>[];
    final usedMuscles = <String>{};
    for (final ex in pool) {
      if (picked.length >= maxExercises) break;
      final m = '${ex['muscle_group'] ?? ''}'.toLowerCase();
      if (!usedMuscles.contains(m)) {
        usedMuscles.add(m);
        picked.add(ex);
      }
    }
    for (final ex in pool) {
      if (picked.length >= maxExercises) break;
      if (!picked.any((p) => p['id'] == ex['id'])) {
        picked.add(ex);
      }
    }

    return picked.asMap().entries.map((entry) {
      final ex = entry.value;
      return {
        'exercise_id': ex['id'],
        'sort_order': entry.key + 1,
        'sets': 3,
        'reps_min': 8,
        'reps_max': 12,
        'rest_seconds': 90,
        'exercises': ex,
      };
    }).toList();
  }
}

class WorkoutDraftStore {
  const WorkoutDraftStore._();

  static String _key(String sessionId) => 'fitforge_session_draft_$sessionId';

  static Future<void> saveDraft(
    String sessionId,
    Map<String, dynamic> payload,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key(sessionId), jsonEncode(payload));
    } catch (_) {
      // Ignore storage errors in constrained test environments.
    }
  }

  static Future<Map<String, dynamic>?> loadDraft(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key(sessionId));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearDraft(String sessionId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key(sessionId));
    } catch (_) {
      // Ignore storage errors cleanly.
    }
  }
}

class ParsedCsvSet {
  const ParsedCsvSet({
    required this.exerciseName,
    required this.setNumber,
    this.weightKg,
    this.reps,
    this.rir,
  });

  final String exerciseName;
  final int setNumber;
  final double? weightKg;
  final int? reps;
  final double? rir;
}

class WorkoutCsvImporter {
  const WorkoutCsvImporter._();

  static List<ParsedCsvSet> parseCsv(String raw) {
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.length < 2) return const [];

    final header = _splitCsvLine(
      lines.first,
    ).map((h) => h.trim().toLowerCase()).toList();
    final exIdx = header.indexWhere(
      (h) => h == 'exercise' || h == 'exercise_title' || h == 'exercise name',
    );
    final setIdx = header.indexWhere(
      (h) => h == 'set_number' || h == 'set_index' || h == 'set order',
    );
    final weightIdx = header.indexWhere(
      (h) => h == 'weight_kg' || h == 'weight' || h == 'kg',
    );
    final repsIdx = header.indexWhere((h) => h == 'reps');
    final rirIdx = header.indexWhere((h) => h == 'rir');
    if (exIdx < 0) return const [];

    final sets = <ParsedCsvSet>[];
    for (var i = 1; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i]);
      if (cols.length <= exIdx) continue;
      final exName = cols[exIdx].trim();
      if (exName.isEmpty) continue;
      final setNum = setIdx >= 0 && setIdx < cols.length
          ? (int.tryParse(cols[setIdx].trim()) ?? i)
          : i;
      final weight = weightIdx >= 0 && weightIdx < cols.length
          ? double.tryParse(cols[weightIdx].trim())
          : null;
      final reps = repsIdx >= 0 && repsIdx < cols.length
          ? int.tryParse(cols[repsIdx].trim())
          : null;
      final rir = rirIdx >= 0 && rirIdx < cols.length
          ? double.tryParse(cols[rirIdx].trim())
          : null;
      if (weight == null && reps == null && rir == null) continue;
      sets.add(
        ParsedCsvSet(
          exerciseName: exName,
          setNumber: setNum < 1 ? 1 : setNum,
          weightKg: weight,
          reps: reps,
          rir: rir,
        ),
      );
    }
    return sets;
  }

  static List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final current = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') {
        inQuotes = !inQuotes;
      } else if (c == ',' && !inQuotes) {
        result.add(current.toString());
        current.clear();
      } else {
        current.write(c);
      }
    }
    result.add(current.toString());
    return result;
  }
}
