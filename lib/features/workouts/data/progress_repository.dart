import 'package:supabase_flutter/supabase_flutter.dart';

class ProgressRepository {
  ProgressRepository(this._client);

  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> getHistory({int limit = 20}) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('No authenticated user.');

    final data = await _client
        .from('workout_logs')
        .select(
          'id, started_at, completed_at, duration_seconds, notes, workout_plans(name), workout_log_sets(set_number, reps, weight_kg, rir, set_type, superset_group, exercise_id, exercises(name, muscle_group, equipment))',
        )
        .eq('user_id', userId)
        .order('started_at', ascending: false)
        .limit(limit);

    return List<Map<String, dynamic>>.from(data);
  }

  Future<List<Map<String, dynamic>>> getExerciseProgress({
    int limit = 12,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('No authenticated user.');

    final data = await _client
        .from('workout_log_sets')
        .select(
          'exercise_id, reps, weight_kg, rir, workout_logs!inner(user_id, completed_at, started_at), exercises(name, muscle_group)',
        )
        .eq('workout_logs.user_id', userId)
        .order('started_at', referencedTable: 'workout_logs', ascending: false)
        .limit(limit * 20);

    return List<Map<String, dynamic>>.from(data);
  }
}

class MuscleGroupVolume {
  const MuscleGroupVolume({
    required this.muscleGroup,
    required this.sets,
    required this.volumeKg,
    required this.sharePct,
  });

  final String muscleGroup;
  final int sets;
  final double volumeKg;
  final double sharePct;
}

class WorkoutStreakMetrics {
  const WorkoutStreakMetrics({
    required this.consecutiveActiveWeeks,
    required this.activeDaysLast14Days,
    required this.last14DaysActivity,
  });

  final int consecutiveActiveWeeks;
  final int activeDaysLast14Days;

  /// Oldest -> newest (length 14), true if at least one completed session occurred that day.
  final List<bool> last14DaysActivity;
}

class ExerciseHighlight {
  const ExerciseHighlight({
    required this.name,
    required this.bestWeightKg,
    required this.bestEstimated1RmKg,
    required this.totalSets,
  });

  final String name;
  final double bestWeightKg;
  final double bestEstimated1RmKg;
  final int totalSets;
}

class AdherenceMetrics {
  const AdherenceMetrics({
    required this.sessionsLast7Days,
    required this.sessionsLast30Days,
    required this.sessionVolumesKg,
    required this.latestVolumeDeltaKg,
  });

  final int sessionsLast7Days;
  final int sessionsLast30Days;
  final List<double> sessionVolumesKg;
  final double? latestVolumeDeltaKg;
}

class WeightTrendPoint {
  const WeightTrendPoint({required this.date, required this.weightKg});

  final DateTime date;
  final double weightKg;
}

class WeightTrendSummary {
  const WeightTrendSummary({
    required this.points,
    required this.latestWeightKg,
    required this.previousDeltaKg,
    required this.baselineDeltaKg,
  });

  final List<WeightTrendPoint> points;
  final double? latestWeightKg;
  final double? previousDeltaKg;
  final double? baselineDeltaKg;

  factory WeightTrendSummary.fromBiometrics(List<Map<String, dynamic>> rows) {
    final parsed = <WeightTrendPoint>[];
    for (final row in rows) {
      final weight = (row['weight_kg'] as num?)?.toDouble();
      final date = DateTime.tryParse('${row['measured_at']}')?.toLocal();
      if (weight != null && weight > 0 && date != null) {
        parsed.add(WeightTrendPoint(date: date, weightKg: weight));
      }
    }
    parsed.sort((a, b) => a.date.compareTo(b.date));
    if (parsed.isEmpty) {
      return const WeightTrendSummary(
        points: [],
        latestWeightKg: null,
        previousDeltaKg: null,
        baselineDeltaKg: null,
      );
    }

    final latest = parsed.last.weightKg;
    final previousDelta = parsed.length >= 2
        ? latest - parsed[parsed.length - 2].weightKg
        : null;
    final baselineDelta = parsed.length >= 2
        ? latest - parsed.first.weightKg
        : null;

    return WeightTrendSummary(
      points: parsed,
      latestWeightKg: latest,
      previousDeltaKg: previousDelta,
      baselineDeltaKg: baselineDelta,
    );
  }
}

class ProgressSummary {
  const ProgressSummary({
    required this.completedSessions,
    required this.totalSets,
    required this.totalVolumeKg,
    required this.bestEstimated1RmKg,
  });

  final int completedSessions;
  final int totalSets;
  final double totalVolumeKg;
  final double bestEstimated1RmKg;

  static double sessionVolume(Map<String, dynamic> session) {
    final rawSets = session['workout_log_sets'];
    if (rawSets is! List) return 0;
    var volume = 0.0;
    for (final raw in rawSets) {
      if (raw is! Map<String, dynamic>) continue;
      final reps = (raw['reps'] as num?)?.toDouble();
      final weight = (raw['weight_kg'] as num?)?.toDouble();
      if (reps != null && reps > 0 && weight != null && weight > 0) {
        volume += weight * reps;
      }
    }
    return volume;
  }

  factory ProgressSummary.fromHistory(List<Map<String, dynamic>> history) {
    var sessions = 0;
    var sets = 0;
    var volume = 0.0;
    var best1Rm = 0.0;

    for (final session in history) {
      if (session['completed_at'] != null) sessions++;
      final rawSets = session['workout_log_sets'];
      if (rawSets is! List) continue;
      for (final raw in rawSets) {
        if (raw is! Map<String, dynamic>) continue;
        final reps = (raw['reps'] as num?)?.toDouble();
        final weight = (raw['weight_kg'] as num?)?.toDouble();
        if (reps == null || reps <= 0) continue;
        sets++;
        if (weight != null && weight > 0) {
          volume += weight * reps;
          final estimated1Rm = reps == 1 ? weight : weight * (1 + reps / 30);
          if (estimated1Rm > best1Rm) best1Rm = estimated1Rm;
        }
      }
    }

    return ProgressSummary(
      completedSessions: sessions,
      totalSets: sets,
      totalVolumeKg: volume,
      bestEstimated1RmKg: best1Rm,
    );
  }

  static AdherenceMetrics adherenceFromHistory(
    List<Map<String, dynamic>> history, {
    DateTime? now,
  }) {
    final reference = (now ?? DateTime.now()).toUtc();
    final cutoff7 = reference.subtract(const Duration(days: 7));
    final cutoff30 = reference.subtract(const Duration(days: 30));

    var last7 = 0;
    var last30 = 0;
    final completedVolumesDesc = <double>[];

    for (final session in history) {
      final completedAtRaw = session['completed_at'] as String?;
      if (completedAtRaw == null) continue;
      final completedAt = DateTime.tryParse(completedAtRaw)?.toUtc();
      if (completedAt != null) {
        if (!completedAt.isBefore(cutoff7)) last7++;
        if (!completedAt.isBefore(cutoff30)) last30++;
      }
      completedVolumesDesc.add(sessionVolume(session));
    }

    final delta = completedVolumesDesc.length >= 2
        ? completedVolumesDesc[0] - completedVolumesDesc[1]
        : null;

    return AdherenceMetrics(
      sessionsLast7Days: last7,
      sessionsLast30Days: last30,
      sessionVolumesKg: completedVolumesDesc.take(8).toList().reversed.toList(),
      latestVolumeDeltaKg: delta,
    );
  }

  static List<ExerciseHighlight> exerciseHighlights(
    List<Map<String, dynamic>> sets,
  ) {
    final grouped = <String, _ExerciseAccumulator>{};
    for (final raw in sets) {
      final ex = raw['exercises'];
      final name = ex is Map<String, dynamic>
          ? (ex['name'] as String?)?.trim()
          : null;
      if (name == null || name.isEmpty) continue;

      final reps = (raw['reps'] as num?)?.toDouble();
      final weight = (raw['weight_kg'] as num?)?.toDouble() ?? 0;
      if (reps == null || reps <= 0) continue;

      final est1Rm = weight <= 0
          ? 0.0
          : (reps == 1 ? weight : weight * (1 + reps / 30));

      final acc = grouped.putIfAbsent(name, () => _ExerciseAccumulator(name));
      acc.totalSets++;
      if (weight > acc.bestWeightKg) acc.bestWeightKg = weight;
      if (est1Rm > acc.bestEstimated1RmKg) acc.bestEstimated1RmKg = est1Rm;
    }

    final list = grouped.values
        .map(
          (acc) => ExerciseHighlight(
            name: acc.name,
            bestWeightKg: acc.bestWeightKg,
            bestEstimated1RmKg: acc.bestEstimated1RmKg,
            totalSets: acc.totalSets,
          ),
        )
        .toList();
    list.sort((a, b) => b.bestEstimated1RmKg.compareTo(a.bestEstimated1RmKg));
    return list;
  }

  static List<MuscleGroupVolume> muscleGroupBreakdown(
    List<Map<String, dynamic>> history, {
    int days = 30,
    DateTime? now,
  }) {
    final reference = (now ?? DateTime.now()).toUtc();
    final cutoff = reference.subtract(Duration(days: days));
    final setsByMuscle = <String, int>{};
    final volumeByMuscle = <String, double>{};
    var totalSets = 0;

    for (final session in history) {
      final completedRaw = session['completed_at'] as String?;
      if (completedRaw == null) continue;
      final completedAt = DateTime.tryParse(completedRaw)?.toUtc();
      if (completedAt == null || completedAt.isBefore(cutoff)) continue;

      final rawSets = session['workout_log_sets'];
      if (rawSets is! List) continue;
      for (final raw in rawSets) {
        if (raw is! Map<String, dynamic>) continue;
        final reps = (raw['reps'] as num?)?.toDouble();
        if (reps == null || reps <= 0) continue;
        final ex = raw['exercises'];
        final rawMuscle = ex is Map<String, dynamic>
            ? (ex['muscle_group'] as String?)?.trim()
            : null;
        final label = (rawMuscle == null || rawMuscle.isEmpty)
            ? 'Other'
            : _formatMuscleLabel(rawMuscle);
        final weight = (raw['weight_kg'] as num?)?.toDouble() ?? 0;

        totalSets++;
        setsByMuscle[label] = (setsByMuscle[label] ?? 0) + 1;
        volumeByMuscle[label] =
            (volumeByMuscle[label] ?? 0) + (weight > 0 ? weight * reps : 0);
      }
    }

    if (totalSets == 0) return const [];

    final list = setsByMuscle.entries
        .map(
          (entry) => MuscleGroupVolume(
            muscleGroup: entry.key,
            sets: entry.value,
            volumeKg: volumeByMuscle[entry.key] ?? 0,
            sharePct: (entry.value / totalSets) * 100,
          ),
        )
        .toList();
    list.sort((a, b) => b.sets.compareTo(a.sets));
    return list;
  }

  static WorkoutStreakMetrics streakFromHistory(
    List<Map<String, dynamic>> history, {
    DateTime? now,
  }) {
    final reference = (now ?? DateTime.now()).toLocal();
    final today = DateTime(reference.year, reference.month, reference.day);
    final completedDays = <DateTime>{};

    for (final session in history) {
      final raw = session['completed_at'] as String?;
      if (raw == null) continue;
      final dt = DateTime.tryParse(raw)?.toLocal();
      if (dt == null) continue;
      completedDays.add(DateTime(dt.year, dt.month, dt.day));
    }

    final last14 = List<bool>.generate(14, (i) {
      final day = today.subtract(Duration(days: 13 - i));
      return completedDays.contains(day);
    });
    final active14Count = last14.where((active) => active).length;

    // Count consecutive Monday-Sunday weeks with >= 1 completed workout.
    DateTime weekStartOf(DateTime date) {
      final d = DateTime(date.year, date.month, date.day);
      return d.subtract(Duration(days: d.weekday - 1));
    }

    final activeWeeks = completedDays.map(weekStartOf).toSet();
    final currentWeek = weekStartOf(today);
    var probe = activeWeeks.contains(currentWeek)
        ? currentWeek
        : currentWeek.subtract(const Duration(days: 7));
    var streak = 0;
    while (activeWeeks.contains(probe)) {
      streak++;
      probe = probe.subtract(const Duration(days: 7));
    }

    return WorkoutStreakMetrics(
      consecutiveActiveWeeks: streak,
      activeDaysLast14Days: active14Count,
      last14DaysActivity: last14,
    );
  }

  static String _formatMuscleLabel(String raw) {
    final normalized = raw.trim().replaceAll('_', ' ');
    if (normalized.isEmpty) return 'Other';
    return normalized
        .split(RegExp(r'\s+'))
        .map(
          (w) => w.isEmpty
              ? ''
              : '${w[0].toUpperCase()}${w.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  static List<double> exercise1RmSeries(
    List<Map<String, dynamic>> sets,
    String exerciseName,
  ) {
    final bySessionDate = <String, ({DateTime date, double best1Rm})>{};
    for (final raw in sets) {
      final ex = raw['exercises'];
      final name = ex is Map<String, dynamic>
          ? (ex['name'] as String?)?.trim()
          : null;
      if (name != exerciseName) continue;
      final reps = (raw['reps'] as num?)?.toDouble();
      final weight = (raw['weight_kg'] as num?)?.toDouble();
      final log = raw['workout_logs'];
      final dateStr = log is Map<String, dynamic>
          ? (log['completed_at'] ?? log['started_at']) as String?
          : null;
      final date = dateStr == null ? null : DateTime.tryParse(dateStr);
      if (reps == null ||
          reps <= 0 ||
          weight == null ||
          weight <= 0 ||
          date == null) {
        continue;
      }
      final est1Rm = reps == 1 ? weight : weight * (1 + reps / 30);
      final dayKey = '${date.year}-${date.month}-${date.day}';
      final prev = bySessionDate[dayKey];
      if (prev == null || est1Rm > prev.best1Rm) {
        bySessionDate[dayKey] = (date: date, best1Rm: est1Rm);
      }
    }
    final ordered = bySessionDate.values.toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    return ordered.map((e) => e.best1Rm).toList();
  }

  static Set<int> monthlyTrainingDays(
    List<Map<String, dynamic>> history, {
    required int year,
    required int month,
  }) {
    final days = <int>{};
    for (final session in history) {
      final raw = session['completed_at'] as String?;
      if (raw == null) continue;
      final dt = DateTime.tryParse(raw)?.toLocal();
      if (dt != null && dt.year == year && dt.month == month) {
        days.add(dt.day);
      }
    }
    return days;
  }

  static String workoutsToCsv(List<Map<String, dynamic>> history) {
    final buf = StringBuffer(
      'date,plan,exercise,set_number,weight_kg,reps,rir,set_type\n',
    );
    for (final session in history) {
      final date = '${session['completed_at'] ?? session['started_at'] ?? ''}';
      final plan = session['workout_plans'];
      final planName = plan is Map<String, dynamic>
          ? '${plan['name'] ?? 'Session'}'
          : 'Session';
      final rawSets = session['workout_log_sets'];
      if (rawSets is! List) continue;
      for (final raw in rawSets) {
        if (raw is! Map<String, dynamic>) continue;
        final ex = raw['exercises'];
        final exName = ex is Map<String, dynamic>
            ? '${ex['name'] ?? 'Exercise'}'
            : 'Exercise';
        buf.writeln(
          '"${date.replaceAll('"', '""')}","${planName.replaceAll('"', '""')}","${exName.replaceAll('"', '""')}",${raw['set_number'] ?? ''},${raw['weight_kg'] ?? ''},${raw['reps'] ?? ''},${raw['rir'] ?? ''},"${raw['set_type'] ?? 'working'}"',
        );
      }
    }
    return buf.toString();
  }
}

class _ExerciseAccumulator {
  _ExerciseAccumulator(this.name);
  final String name;
  double bestWeightKg = 0;
  double bestEstimated1RmKg = 0;
  int totalSets = 0;
}
