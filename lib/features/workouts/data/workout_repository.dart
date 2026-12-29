import 'package:supabase_flutter/supabase_flutter.dart';

class WorkoutValidator {
  const WorkoutValidator._();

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
            'id, exercise_id, sort_order, sets, reps_min, reps_max, rest_seconds, target_rir, notes, exercises(id, name, muscle_group, equipment)',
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

  Future<List<Map<String, dynamic>>> getRecentSessions({int limit = 10}) async {
    final userId = _currentUserId();
    return List<Map<String, dynamic>>.from(
      await _client
          .from('workout_logs')
          .select(
            'id, plan_id, started_at, completed_at, notes, workout_plans(name)',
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
  }) async {
    _currentUserId();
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
        })
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Workout set was not saved.');
    }
  }

  Future<void> completeSession(String workoutLogId, {String? notes}) async {
    final userId = _currentUserId();
    final cleanNotes = notes?.trim();
    final row = await _client
        .from('workout_logs')
        .update({
          'completed_at': DateTime.now().toUtc().toIso8601String(),
          'notes': (cleanNotes == null || cleanNotes.isEmpty)
              ? null
              : cleanNotes,
        })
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
