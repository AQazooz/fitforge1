import 'package:supabase_flutter/supabase_flutter.dart';

class DashboardSnapshot {
  const DashboardSnapshot({
    required this.profile,
    required this.latestBiometrics,
    this.todayCalories = 0,
    this.calorieTarget = 2400,
    this.todayProteinG = 0,
    this.todayCarbsG = 0,
    this.todayFatG = 0,
    this.todayWaterMl = 0,
    this.completedSessions = 0,
    this.activePlanName,
    this.planCount = 0,
    this.heatmapDays = const [],
  });

  final Map<String, dynamic>? profile;
  final Map<String, dynamic>? latestBiometrics;
  final int todayCalories;
  final int calorieTarget;
  final double todayProteinG;
  final double todayCarbsG;
  final double todayFatG;
  final int todayWaterMl;
  final int completedSessions;
  final String? activePlanName;
  final int planCount;
  final List<int> heatmapDays;
}

class DashboardRepository {
  DashboardRepository(this._client);

  final SupabaseClient _client;

  Future<DashboardSnapshot> loadSnapshot() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No authenticated user.');
    }

    final profile = await _client
        .from('users_profiles')
        .select('display_name, height_cm, unit_system, training_level, goal')
        .eq('id', userId)
        .maybeSingle();

    final biometrics = await _client
        .from('athlete_biometrics')
        .select(
          'measured_at, weight_kg, body_fat_pct, muscle_mass_kg, bmi, waist_cm',
        )
        .eq('user_id', userId)
        .order('measured_at', ascending: false)
        .limit(1)
        .maybeSingle();

    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = todayStart.add(const Duration(days: 1));
    final todayIso =
        '${todayStart.year.toString().padLeft(4, '0')}-${todayStart.month.toString().padLeft(2, '0')}-${todayStart.day.toString().padLeft(2, '0')}';

    final results = await Future.wait<dynamic>([
      _client
          .from('nutrition_targets')
          .select('calories')
          .eq('user_id', userId)
          .order('effective_from', ascending: false)
          .limit(1)
          .maybeSingle()
          .catchError((_) => null),
      _client
          .from('nutrition_logs')
          .select('calories, protein_g, carbs_g, fat_g')
          .eq('user_id', userId)
          .gte('consumed_at', todayStart.toUtc().toIso8601String())
          .lt('consumed_at', todayEnd.toUtc().toIso8601String())
          .catchError((_) => <Map<String, dynamic>>[]),
      _client
          .from('water_logs')
          .select('amount_ml')
          .eq('user_id', userId)
          .eq('logged_on', todayIso)
          .catchError((_) => <Map<String, dynamic>>[]),
      _client
          .from('workout_plans')
          .select('name')
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .catchError((_) => <Map<String, dynamic>>[]),
      _client
          .from('workout_logs')
          .select('started_at')
          .eq('user_id', userId)
          .order('started_at', ascending: false)
          .limit(40)
          .catchError((_) => <Map<String, dynamic>>[]),
    ]);

    final targetRow = results[0] as Map<String, dynamic>?;
    final mealRows = List<Map<String, dynamic>>.from(results[1] as List);
    final waterRows = List<Map<String, dynamic>>.from(results[2] as List);
    final planRows = List<Map<String, dynamic>>.from(results[3] as List);
    final workoutRows = List<Map<String, dynamic>>.from(results[4] as List);

    final calTarget = (targetRow?['calories'] as num?)?.toInt() ?? 2400;
    final calSum = mealRows.fold<int>(
      0,
      (sum, row) => sum + ((row['calories'] as num?)?.toInt() ?? 0),
    );
    final proSum = mealRows.fold<double>(
      0,
      (sum, row) => sum + ((row['protein_g'] as num?)?.toDouble() ?? 0),
    );
    final carbSum = mealRows.fold<double>(
      0,
      (sum, row) => sum + ((row['carbs_g'] as num?)?.toDouble() ?? 0),
    );
    final fatSum = mealRows.fold<double>(
      0,
      (sum, row) => sum + ((row['fat_g'] as num?)?.toDouble() ?? 0),
    );
    final waterSum = waterRows.fold<int>(
      0,
      (sum, row) => sum + ((row['amount_ml'] as num?)?.toInt() ?? 0),
    );

    final heatmap = List<int>.filled(14, 0);
    for (final row in workoutRows) {
      final dt = DateTime.tryParse('${row['started_at']}')?.toLocal();
      if (dt == null) continue;
      final diffDays = todayStart
          .difference(DateTime(dt.year, dt.month, dt.day))
          .inDays;
      if (diffDays >= 0 && diffDays < 14) {
        final slot = 13 - diffDays;
        heatmap[slot] = (heatmap[slot] + 2).clamp(1, 3);
      }
    }

    return DashboardSnapshot(
      profile: profile,
      latestBiometrics: biometrics,
      todayCalories: calSum,
      calorieTarget: calTarget,
      todayProteinG: proSum,
      todayCarbsG: carbSum,
      todayFatG: fatSum,
      todayWaterMl: waterSum,
      completedSessions: workoutRows.length,
      activePlanName: planRows.isNotEmpty
          ? '${planRows.first['name'] ?? ''}'
          : null,
      planCount: planRows.length,
      heatmapDays: heatmap,
    );
  }
}
