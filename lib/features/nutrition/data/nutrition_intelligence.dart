import 'dart:math' as math;

class AdaptiveNutritionReview {
  const AdaptiveNutritionReview({
    required this.suggestedCalories,
    required this.deltaCalories,
    required this.weightDeltaKg,
    required this.averageLoggedCalories,
    required this.summary,
  });

  final int suggestedCalories;
  final int deltaCalories;
  final double weightDeltaKg;
  final int averageLoggedCalories;
  final String summary;
}

class NutritionRecommendation {
  const NutritionRecommendation({
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.fiberG,
    required this.method,
  });

  final int calories;
  final double proteinG;
  final double carbsG;
  final double fatG;
  final double fiberG;
  final String method;
}

class NutritionIntelligence {
  static NutritionRecommendation calculate({
    required Map<String, dynamic> profile,
    required Map<String, dynamic>? biometrics,
  }) {
    final height = _number(profile['height_cm']);
    final weight = _number(biometrics?['weight_kg']);
    final sex = profile['sex'] as String?;
    final goal = profile['goal'] as String? ?? 'maintenance';
    final level = profile['training_level'] as String? ?? 'beginner';
    final dob = _date(profile['date_of_birth']);
    final bodyFat = _number(biometrics?['body_fat_pct']);

    if (height == null || weight == null || height <= 0 || weight <= 0) {
      throw StateError('Add height and a current body weight first.');
    }

    final age = dob == null ? null : _ageAt(dob, DateTime.now());
    double bmr;
    String method;

    if (bodyFat != null && bodyFat > 5 && bodyFat < 60) {
      final leanMass = weight * (1 - bodyFat / 100);
      bmr = 370 + (21.6 * leanMass);
      method = 'Katch-McArdle estimate using body-fat data.';
    } else if (age != null && age > 0 && sex != null) {
      bmr = 10 * weight + 6.25 * height - 5 * age + (sex == 'male' ? 5 : -161);
      method = 'Mifflin-St Jeor estimate using profile data.';
    } else {
      bmr = 22 * weight;
      method =
          'Fallback estimate; add sex and date of birth for personalization.';
    }

    final activity = switch (level) {
      'advanced' => 1.6,
      'intermediate' => 1.5,
      _ => 1.4,
    };

    var calories = bmr * activity;
    calories *= switch (goal) {
      'muscle_gain' => 1.10,
      'fat_loss' => 0.85,
      'performance' => 1.05,
      _ => 1.0,
    };

    final safeCalories = calories.round().clamp(1200, 5000);
    final protein = weight * (goal == 'fat_loss' ? 1.8 : 1.6);
    final fat = (safeCalories * 0.25) / 9;
    final remaining = math.max(0, safeCalories - (protein * 4) - (fat * 9));
    final carbs = remaining / 4;
    final fiber = math.max(20, safeCalories / 1000 * 14).toDouble();

    return NutritionRecommendation(
      calories: safeCalories,
      proteinG: protein,
      carbsG: carbs,
      fatG: fat,
      fiberG: fiber,
      method: method,
    );
  }

  static AdaptiveNutritionReview? adaptiveReview({
    required String goal,
    required int currentTargetCalories,
    required List<Map<String, dynamic>> biometricsDesc,
    required List<Map<String, dynamic>> recentLogs,
  }) {
    final points = <({DateTime date, double weight})>[];
    for (final row in biometricsDesc) {
      final w = _number(row['weight_kg']);
      final d = _date(row['measured_at']);
      if (w != null && w > 0 && d != null) points.add((date: d, weight: w));
    }
    if (points.length < 2) return null;
    points.sort((a, b) => a.date.compareTo(b.date));

    final dayTotals = <String, int>{};
    for (final log in recentLogs) {
      final d = _date(log['consumed_at'])?.toLocal();
      final kcal = (log['calories'] as num?)?.toInt() ?? 0;
      if (d == null || kcal <= 0) continue;
      final key = '${d.year}-${d.month}-${d.day}';
      dayTotals[key] = (dayTotals[key] ?? 0) + kcal;
    }
    final avgCalories = dayTotals.isEmpty
        ? currentTargetCalories
        : (dayTotals.values.reduce((a, b) => a + b) / dayTotals.length).round();

    final weightDelta = points.last.weight - points.first.weight;
    int adjustment = 0;
    String summary;

    if (goal == 'fat_loss') {
      if (weightDelta >= -0.05) {
        adjustment = -150;
        summary =
            'Weight stayed steady across recent check-ins; trimming ~150 kcal helps restore steady fat-loss pace.';
      } else if (weightDelta <= -1.2) {
        adjustment = 150;
        summary =
            'Weight dropped quickly recently; adding ~150 kcal protects lean mass and recovery.';
      } else {
        summary =
            'Your current calorie target aligns well with your fat-loss rate.';
      }
    } else if (goal == 'muscle_gain') {
      if (weightDelta <= 0.05) {
        adjustment = 150;
        summary =
            'Scale trend has plateaued; adding ~150 kcal supports progressive lean-mass gains.';
      } else if (weightDelta >= 0.9) {
        adjustment = -100;
        summary =
            'Weight is climbing quickly; easing by 100 kcal keeps surplus lean.';
      } else {
        summary =
            'Your surplus pace is tracking right in the lean-gain sweet spot.';
      }
    } else {
      if (weightDelta.abs() > 0.6) {
        adjustment = weightDelta > 0 ? -120 : 120;
        summary =
            'Slight drift from baseline; fine-tuning calories keeps maintenance steady.';
      } else {
        summary =
            'Weight and average intake are well balanced for maintenance.';
      }
    }

    final suggested = (currentTargetCalories + adjustment).clamp(1200, 5000);
    return AdaptiveNutritionReview(
      suggestedCalories: suggested,
      deltaCalories: suggested - currentTargetCalories,
      weightDeltaKg: weightDelta,
      averageLoggedCalories: avgCalories,
      summary: summary,
    );
  }

  static double? _number(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse('$value');
  }

  static DateTime? _date(dynamic value) =>
      value == null ? null : DateTime.tryParse('$value');

  static int _ageAt(DateTime birthDate, DateTime today) {
    var age = today.year - birthDate.year;
    final birthdayPassed =
        today.month > birthDate.month ||
        (today.month == birthDate.month && today.day >= birthDate.day);
    if (!birthdayPassed) age--;
    return age;
  }
}
