import 'package:supabase_flutter/supabase_flutter.dart';

class NutritionValidator {
  const NutritionValidator._();

  static void validateMacro(double value, String name) {
    if (!value.isFinite || value < 0 || value > 1000) {
      throw ArgumentError.value(value, name, 'must be between 0 and 1000');
    }
  }

  static void validateTarget({
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required double fiberG,
  }) {
    if (calories < 500 || calories > 15000) {
      throw ArgumentError.value(
        calories,
        'calories',
        'must be between 500 and 15000',
      );
    }
    validateMacro(proteinG, 'proteinG');
    validateMacro(carbsG, 'carbsG');
    validateMacro(fatG, 'fatG');
    validateMacro(fiberG, 'fiberG');
  }

  static void validateFood({
    required String foodName,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required String servingSize,
  }) {
    if (foodName.trim().isEmpty) {
      throw ArgumentError('Food name is required.');
    }
    if (servingSize.trim().isEmpty) {
      throw ArgumentError('Serving size is required.');
    }
    if (calories < 0 || calories > 10000) {
      throw ArgumentError.value(
        calories,
        'calories',
        'must be between 0 and 10000',
      );
    }
    validateMacro(proteinG, 'proteinG');
    validateMacro(carbsG, 'carbsG');
    validateMacro(fatG, 'fatG');
  }
}

class NutritionDay {
  const NutritionDay({
    required this.target,
    required this.logs,
    this.waterMl = 0,
  });

  final Map<String, dynamic>? target;
  final List<Map<String, dynamic>> logs;
  final int waterMl;

  int get calories => logs.fold<int>(
    0,
    (sum, row) => sum + ((row['calories'] as num?)?.toInt() ?? 0),
  );
  double get protein => logs.fold<double>(
    0,
    (sum, row) => sum + ((row['protein_g'] as num?)?.toDouble() ?? 0),
  );
  double get carbs => logs.fold<double>(
    0,
    (sum, row) => sum + ((row['carbs_g'] as num?)?.toDouble() ?? 0),
  );
  double get fat => logs.fold<double>(
    0,
    (sum, row) => sum + ((row['fat_g'] as num?)?.toDouble() ?? 0),
  );
  double get fiber => logs.fold<double>(
    0,
    (sum, row) => sum + ((row['fiber_g'] as num?)?.toDouble() ?? 0),
  );

  num? get targetCalories => target?['calories'] as num?;
  num? get targetProtein => target?['protein_g'] as num?;
  num? get targetCarbs => target?['carbs_g'] as num?;
  num? get targetFat => target?['fat_g'] as num?;
  num? get targetFiber => target?['fiber_g'] as num?;

  int? get remainingCalories =>
      targetCalories == null ? null : targetCalories!.toInt() - calories;

  ({double proteinPct, double carbsPct, double fatPct}) get macroEnergyShares {
    final pCal = protein * 4;
    final cCal = carbs * 4;
    final fCal = fat * 9;
    final total = pCal + cCal + fCal;
    if (total <= 0) {
      return (proteinPct: 0, carbsPct: 0, fatPct: 0);
    }
    return (
      proteinPct: (pCal / total) * 100,
      carbsPct: (cCal / total) * 100,
      fatPct: (fCal / total) * 100,
    );
  }
}

class NutritionRepository {
  NutritionRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('No authenticated user.');
    return id;
  }

  Future<NutritionDay> loadDay(DateTime day) async {
    final start = DateTime(day.year, day.month, day.day);
    final end = start.add(const Duration(days: 1));

    final target = await _client
        .from('nutrition_targets')
        .select(
          'id, effective_from, calories, protein_g, carbs_g, fat_g, fiber_g',
        )
        .eq('user_id', _userId)
        .lte('effective_from', _dateOnly(start))
        .order('effective_from', ascending: false)
        .limit(1)
        .maybeSingle();

    final logs = await _client
        .from('nutrition_logs')
        .select(
          'id, consumed_at, meal_type, food_name, calories, protein_g, carbs_g, fat_g, fiber_g, serving_size',
        )
        .eq('user_id', _userId)
        .gte('consumed_at', start.toUtc().toIso8601String())
        .lt('consumed_at', end.toUtc().toIso8601String())
        .order('consumed_at', ascending: false);

    final waterRows = await _client
        .from('water_logs')
        .select('amount_ml')
        .eq('user_id', _userId)
        .eq('logged_on', _dateOnly(start));
    final waterMl = List<Map<String, dynamic>>.from(waterRows).fold<int>(
      0,
      (sum, row) => sum + ((row['amount_ml'] as num?)?.toInt() ?? 0),
    );

    return NutritionDay(
      target: target,
      logs: List<Map<String, dynamic>>.from(logs),
      waterMl: waterMl,
    );
  }

  Future<Map<String, dynamic>> loadNutritionContext() async {
    final profile = await _client
        .from('users_profiles')
        .select('date_of_birth, sex, height_cm, training_level, goal')
        .eq('id', _userId)
        .maybeSingle();
    if (profile == null) {
      throw StateError('Complete your profile first.');
    }

    final biometrics = await _client
        .from('athlete_biometrics')
        .select('weight_kg, body_fat_pct, measured_at')
        .eq('user_id', _userId)
        .order('measured_at', ascending: false)
        .limit(1)
        .maybeSingle();

    return {
      'profile': Map<String, dynamic>.from(profile),
      'biometrics': biometrics,
    };
  }

  Future<void> saveTarget({
    required DateTime effectiveFrom,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    required double fiberG,
  }) async {
    final userId = _userId;
    NutritionValidator.validateTarget(
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      fiberG: fiberG,
    );
    final row = await _client
        .from('nutrition_targets')
        .upsert({
          'user_id': userId,
          'effective_from': _dateOnly(effectiveFrom),
          'calories': calories,
          'protein_g': proteinG,
          'carbs_g': carbsG,
          'fat_g': fatG,
          'fiber_g': fiberG,
        }, onConflict: 'user_id,effective_from')
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Nutrition target was not saved.');
    }
  }

  Future<void> addFood({
    required DateTime consumedAt,
    required String foodName,
    required String mealType,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    double fiberG = 0,
    required String servingSize,
  }) async {
    final userId = _userId;
    NutritionValidator.validateFood(
      foodName: foodName,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      servingSize: servingSize,
    );
    NutritionValidator.validateMacro(fiberG, 'fiberG');
    final row = await _client
        .from('nutrition_logs')
        .insert({
          'user_id': userId,
          'consumed_at': consumedAt.toUtc().toIso8601String(),
          'meal_type': normalizeMealType(mealType),
          'food_name': foodName.trim(),
          'calories': calories,
          'protein_g': proteinG,
          'carbs_g': carbsG,
          'fat_g': fatG,
          'fiber_g': fiberG,
          'serving_size': servingSize.trim(),
        })
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Food entry was not saved.');
    }
  }

  Future<void> updateFood({
    required String id,
    required String foodName,
    required String mealType,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    double fiberG = 0,
    required String servingSize,
  }) async {
    final userId = _userId;
    NutritionValidator.validateFood(
      foodName: foodName,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      servingSize: servingSize,
    );
    NutritionValidator.validateMacro(fiberG, 'fiberG');
    final row = await _client
        .from('nutrition_logs')
        .update({
          'meal_type': normalizeMealType(mealType),
          'food_name': foodName.trim(),
          'calories': calories,
          'protein_g': proteinG,
          'carbs_g': carbsG,
          'fat_g': fatG,
          'fiber_g': fiberG,
          'serving_size': servingSize.trim(),
        })
        .eq('id', id)
        .eq('user_id', userId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Food entry was not found.');
    }
  }

  Future<void> deleteFood(String id) async {
    final row = await _client
        .from('nutrition_logs')
        .delete()
        .eq('id', id)
        .eq('user_id', _userId)
        .select('id')
        .maybeSingle();
    if (row == null) {
      throw StateError('Food entry was not found.');
    }
  }

  Future<int> copyDayMeals({
    required DateTime fromDay,
    required DateTime toDay,
  }) async {
    final userId = _userId;
    final source = DateTime(fromDay.year, fromDay.month, fromDay.day);
    final dest = DateTime(toDay.year, toDay.month, toDay.day);
    if (source == dest) {
      throw ArgumentError('Source and destination day must be different.');
    }

    final sourceLogs = await _client
        .from('nutrition_logs')
        .select(
          'consumed_at, meal_type, food_name, calories, protein_g, carbs_g, fat_g, serving_size',
        )
        .eq('user_id', userId)
        .gte('consumed_at', source.toUtc().toIso8601String())
        .lt(
          'consumed_at',
          source.add(const Duration(days: 1)).toUtc().toIso8601String(),
        )
        .order('consumed_at', ascending: true);

    final rows = List<Map<String, dynamic>>.from(sourceLogs);
    if (rows.isEmpty) return 0;

    final inserts = rows.map((entry) {
      final oldTime =
          DateTime.tryParse('${entry['consumed_at']}')?.toLocal() ??
          DateTime(dest.year, dest.month, dest.day, 12);
      final shifted = DateTime(
        dest.year,
        dest.month,
        dest.day,
        oldTime.hour,
        oldTime.minute,
      );
      return {
        'user_id': userId,
        'consumed_at': shifted.toUtc().toIso8601String(),
        'meal_type': entry['meal_type'],
        'food_name': entry['food_name'],
        'calories': entry['calories'],
        'protein_g': entry['protein_g'],
        'carbs_g': entry['carbs_g'],
        'fat_g': entry['fat_g'],
        'serving_size': entry['serving_size'],
      };
    }).toList();

    await _client.from('nutrition_logs').insert(inserts);
    return inserts.length;
  }

  Future<void> addWater({required DateTime day, required int amountMl}) async {
    final userId = _userId;
    if (amountMl <= 0 || amountMl > 10000) {
      throw ArgumentError.value(amountMl, 'amountMl', 'must be 1..10000');
    }
    await _client.from('water_logs').insert({
      'user_id': userId,
      'logged_on': _dateOnly(DateTime(day.year, day.month, day.day)),
      'amount_ml': amountMl,
    });
  }

  Future<List<Map<String, dynamic>>> getSavedMeals() async {
    final userId = _userId;
    final rows = await _client
        .from('saved_meals')
        .select(
          'id, name, meal_type, calories, protein_g, carbs_g, fat_g, fiber_g, serving_size',
        )
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> saveMealTemplate({
    required String name,
    required String mealType,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    double fiberG = 0,
    required String servingSize,
  }) async {
    final userId = _userId;
    NutritionValidator.validateFood(
      foodName: name,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      servingSize: servingSize,
    );
    await _client.from('saved_meals').insert({
      'user_id': userId,
      'name': name.trim(),
      'meal_type': normalizeMealType(mealType),
      'calories': calories,
      'protein_g': proteinG,
      'carbs_g': carbsG,
      'fat_g': fatG,
      'fiber_g': fiberG,
      'serving_size': servingSize.trim(),
    });
  }

  Future<void> deleteSavedMeal(String id) async {
    final row = await _client
        .from('saved_meals')
        .delete()
        .eq('id', id)
        .eq('user_id', _userId)
        .select('id')
        .maybeSingle();
    if (row == null) throw StateError('Saved meal was not found.');
  }

  Future<Map<String, dynamic>> loadAdaptiveHistory() async {
    final userId = _userId;
    final cutoff = DateTime.now().subtract(const Duration(days: 14));
    final biometrics = await _client
        .from('athlete_biometrics')
        .select('weight_kg, measured_at')
        .eq('user_id', userId)
        .order('measured_at', ascending: false)
        .limit(14);
    final logs = await _client
        .from('nutrition_logs')
        .select('consumed_at, calories')
        .eq('user_id', userId)
        .gte('consumed_at', cutoff.toUtc().toIso8601String());
    final currentTarget = await _client
        .from('nutrition_targets')
        .select('calories')
        .eq('user_id', userId)
        .order('effective_from', ascending: false)
        .limit(1)
        .maybeSingle();
    return {
      'biometrics': List<Map<String, dynamic>>.from(biometrics),
      'logs': List<Map<String, dynamic>>.from(logs),
      'currentTarget': currentTarget?['calories'] as num?,
    };
  }

  Future<String> exportRecentLogsCsv({int days = 30}) async {
    final userId = _userId;
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final rows = await _client
        .from('nutrition_logs')
        .select(
          'consumed_at, meal_type, food_name, calories, protein_g, carbs_g, fat_g, fiber_g, serving_size',
        )
        .eq('user_id', userId)
        .gte('consumed_at', cutoff.toUtc().toIso8601String())
        .order('consumed_at', ascending: false);
    return nutritionToCsv(List<Map<String, dynamic>>.from(rows));
  }

  static String nutritionToCsv(List<Map<String, dynamic>> logs) {
    final buf = StringBuffer(
      'date,meal_type,food_name,serving_size,calories,protein_g,carbs_g,fat_g,fiber_g\n',
    );
    for (final row in logs) {
      final date = '${row['consumed_at'] ?? ''}';
      final meal = '${row['meal_type'] ?? 'snack'}';
      final food = '${row['food_name'] ?? ''}'.replaceAll('"', '""');
      final serving = '${row['serving_size'] ?? ''}'.replaceAll('"', '""');
      buf.writeln(
        '"$date","$meal","$food","$serving",${row['calories'] ?? 0},${row['protein_g'] ?? 0},${row['carbs_g'] ?? 0},${row['fat_g'] ?? 0},${row['fiber_g'] ?? 0}',
      );
    }
    return buf.toString();
  }

  static const mealLabels = <String, String>{
    'breakfast': 'Breakfast',
    'lunch': 'Lunch',
    'dinner': 'Dinner',
    'snack': 'Snack',
    'pre_workout': 'Pre-workout',
    'post_workout': 'Post-workout',
  };

  static const _mealTypes = {
    'breakfast',
    'lunch',
    'dinner',
    'snack',
    'pre_workout',
    'post_workout',
  };

  static String normalizeMealType(String mealType) {
    final normalized = mealType.trim().toLowerCase().replaceAll(' ', '_');
    return _mealTypes.contains(normalized) ? normalized : 'snack';
  }

  static String formatMealTypeLabel(String? mealType) {
    if (mealType == null) return 'Snack';
    return mealLabels[normalizeMealType(mealType)] ?? 'Snack';
  }

  static String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
