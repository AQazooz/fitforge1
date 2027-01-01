import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitforge/app/fitforge_theme.dart';
import 'package:fitforge/features/nutrition/data/nutrition_repository.dart';
import 'package:fitforge/features/nutrition/presentation/nutrition_page.dart';

void main() {
  test('NutritionValidator enforces safe macro and calorie bounds', () {
    expect(
      () => NutritionValidator.validateTarget(
        calories: 300,
        proteinG: 150,
        carbsG: 200,
        fatG: 60,
        fiberG: 30,
      ),
      throwsArgumentError,
    );
    expect(
      () => NutritionValidator.validateFood(
        foodName: '  ',
        calories: 200,
        proteinG: 20,
        carbsG: 10,
        fatG: 5,
        servingSize: '100g',
      ),
      throwsArgumentError,
    );
    expect(
      () => NutritionValidator.validateFood(
        foodName: 'Chicken breast',
        calories: 165,
        proteinG: -1,
        carbsG: 0,
        fatG: 3.6,
        servingSize: '100g',
      ),
      throwsArgumentError,
    );

    NutritionValidator.validateTarget(
      calories: 2200,
      proteinG: 160,
      carbsG: 220,
      fatG: 70,
      fiberG: 30,
    );
    NutritionValidator.validateFood(
      foodName: 'Chicken breast',
      calories: 165,
      proteinG: 31,
      carbsG: 0,
      fatG: 3.6,
      servingSize: '100 g',
    );
  });

  test('NutritionRepository requires authentication on updateFood', () async {
    final client = SupabaseClient('https://example.supabase.co', 'test-key');
    final repo = NutritionRepository(client);

    await expectLater(
      repo.updateFood(
        id: 'entry-1',
        foodName: 'Oats',
        mealType: 'breakfast',
        calories: 190,
        proteinG: 6.5,
        carbsG: 32,
        fatG: 3.5,
        servingSize: '50 g',
      ),
      throwsA(isA<StateError>()),
    );
  });

  testWidgets('NutritionPage renders empty day and populated macro summary', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('empty-nutrition'),
        overrides: [
          nutritionDayProvider.overrideWith(
            (ref, day) async => const NutritionDay(target: null, logs: []),
          ),
        ],
        child: MaterialApp(
          theme: FitForgeTheme.dark,
          home: const NutritionPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No food logged for this day yet.'), findsOneWidget);
    expect(find.text('Set your daily targets'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('filled-nutrition'),
        overrides: [
          nutritionDayProvider.overrideWith(
            (ref, day) async => const NutritionDay(
              target: {
                'calories': 2400,
                'protein_g': 170,
                'carbs_g': 250,
                'fat_g': 75,
                'fiber_g': 32,
              },
              logs: [
                {
                  'id': 'log-1',
                  'food_name': 'Grilled Chicken',
                  'meal_type': 'lunch',
                  'serving_size': '200 g',
                  'calories': 330,
                  'protein_g': 62,
                  'carbs_g': 0,
                  'fat_g': 7.2,
                },
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: FitForgeTheme.dark,
          home: const NutritionPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Grilled Chicken'), findsOneWidget);
    expect(find.text('330 kcal'), findsNWidgets(2));
    expect(find.text('2070 kcal left'), findsOneWidget);
    expect(find.text('Copy yesterday'), findsOneWidget);
    expect(find.text('Hydration'), findsOneWidget);
    expect(find.text('Daily fiber goal: 32 g'), findsOneWidget);
  });

  test(
    'NutritionDay computes remainingCalories, fiber, water, and macroEnergyShares',
    () {
      const day = NutritionDay(
        target: {'calories': 2000},
        logs: [
          {
            'calories': 500,
            'protein_g': 50,
            'carbs_g': 50,
            'fat_g': 11.111,
            'fiber_g': 8.5,
          },
        ],
        waterMl: 1250,
      );
      expect(day.remainingCalories, 1500);
      expect(day.fiber, closeTo(8.5, 0.01));
      expect(day.waterMl, 1250);
      final split = day.macroEnergyShares;
      expect(split.proteinPct, closeTo(40, 0.5));
      expect(split.carbsPct, closeTo(40, 0.5));
      expect(split.fatPct, closeTo(20, 0.5));
    },
  );

  test(
    'NutritionRepository requires authentication on copyDayMeals and addWater',
    () async {
      final client = SupabaseClient('https://example.supabase.co', 'test-key');
      final repo = NutritionRepository(client);
      await expectLater(
        repo.copyDayMeals(
          fromDay: DateTime(2026, 8, 27),
          toDay: DateTime(2026, 8, 28),
        ),
        throwsA(isA<StateError>()),
      );
      await expectLater(
        repo.addWater(day: DateTime(2026, 8, 28), amountMl: 250),
        throwsA(isA<StateError>()),
      );
    },
  );

  test('NutritionRepository formats nutrition logs cleanly as CSV', () {
    final csv = NutritionRepository.nutritionToCsv([
      {
        'consumed_at': '2026-08-28T12:00:00Z',
        'meal_type': 'lunch',
        'food_name': 'Chicken Kabsa',
        'serving_size': '250 g',
        'calories': 395,
        'protein_g': 29,
        'carbs_g': 44,
        'fat_g': 11,
        'fiber_g': 2.5,
      },
    ]);
    expect(
      csv,
      contains(
        'date,meal_type,food_name,serving_size,calories,protein_g,carbs_g,fat_g,fiber_g',
      ),
    );
    expect(csv, contains('"Chicken Kabsa","250 g",395,29,44,11,2.5'));
  });
}
