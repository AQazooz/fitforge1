import 'package:flutter_test/flutter_test.dart';

import 'package:fitforge/features/nutrition/data/nutrition_intelligence.dart';

void main() {
  test('nutrition recommendation uses body-fat method when available', () {
    final result = NutritionIntelligence.calculate(
      profile: {
        'height_cm': 170,
        'date_of_birth': '1995-01-01',
        'sex': 'male',
        'training_level': 'intermediate',
        'goal': 'muscle_gain',
      },
      biometrics: {'weight_kg': 70, 'body_fat_pct': 15},
    );

    expect(result.calories, greaterThan(2000));
    expect(result.proteinG, closeTo(112, 0.01));
    expect(result.fatG, greaterThan(0));
    expect(result.carbsG, greaterThan(0));
    expect(result.method, contains('Katch-McArdle'));
  });

  test('nutrition recommendation fails without height and weight', () {
    expect(
      () => NutritionIntelligence.calculate(
        profile: {'height_cm': null, 'goal': 'maintenance'},
        biometrics: {'weight_kg': null},
      ),
      throwsStateError,
    );
  });

  test(
    'adaptiveReview trims calories on fat_loss plateau and adds on muscle_gain plateau',
    () {
      final fatLoss = NutritionIntelligence.adaptiveReview(
        goal: 'fat_loss',
        currentTargetCalories: 2200,
        biometricsDesc: [
          {'measured_at': '2026-08-28T08:00:00Z', 'weight_kg': 80.0},
          {'measured_at': '2026-08-14T08:00:00Z', 'weight_kg': 80.0},
        ],
        recentLogs: [
          {'consumed_at': '2026-08-27T12:00:00Z', 'calories': 2150},
        ],
      );
      expect(fatLoss, isNotNull);
      expect(fatLoss!.deltaCalories, -150);
      expect(fatLoss.suggestedCalories, 2050);

      final gain = NutritionIntelligence.adaptiveReview(
        goal: 'muscle_gain',
        currentTargetCalories: 2700,
        biometricsDesc: [
          {'measured_at': '2026-08-28T08:00:00Z', 'weight_kg': 75.0},
          {'measured_at': '2026-08-14T08:00:00Z', 'weight_kg': 75.2},
        ],
        recentLogs: const [],
      );
      expect(gain, isNotNull);
      expect(gain!.deltaCalories, 150);
      expect(gain.suggestedCalories, 2850);
    },
  );
}
