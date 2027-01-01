import 'package:supabase_flutter/supabase_flutter.dart';

class BiometricsRepository {
  BiometricsRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('No authenticated user.');
    return id;
  }

  Future<List<Map<String, dynamic>>> getHistory({int limit = 30}) async {
    final data = await _client
        .from('athlete_biometrics')
        .select(
          'id, measured_at, weight_kg, body_fat_pct, muscle_mass_kg, bmi, waist_cm, notes',
        )
        .eq('user_id', _userId)
        .order('measured_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<Map<String, dynamic>?> getLatestMeasurement() async {
    return _client
        .from('athlete_biometrics')
        .select(
          'id, measured_at, weight_kg, body_fat_pct, muscle_mass_kg, bmi, waist_cm, notes',
        )
        .eq('user_id', _userId)
        .order('measured_at', ascending: false)
        .limit(1)
        .maybeSingle();
  }

  Future<void> addMeasurement({
    required DateTime measuredAt,
    required double weightKg,
    double? bodyFatPct,
    double? muscleMassKg,
    double? waistCm,
    String? notes,
  }) async {
    if (!weightKg.isFinite || weightKg <= 0 || weightKg > 500) {
      throw ArgumentError.value(weightKg, 'weightKg', 'must be > 0 and <= 500');
    }
    if (bodyFatPct != null &&
        (!bodyFatPct.isFinite || bodyFatPct < 0 || bodyFatPct > 100)) {
      throw ArgumentError.value(
        bodyFatPct,
        'bodyFatPct',
        'must be between 0 and 100',
      );
    }
    if (muscleMassKg != null &&
        (!muscleMassKg.isFinite || muscleMassKg < 0 || muscleMassKg > 300)) {
      throw ArgumentError.value(
        muscleMassKg,
        'muscleMassKg',
        'must be between 0 and 300',
      );
    }
    if (waistCm != null &&
        (!waistCm.isFinite || waistCm <= 0 || waistCm > 300)) {
      throw ArgumentError.value(waistCm, 'waistCm', 'must be > 0 and <= 300');
    }

    final profile = await _client
        .from('users_profiles')
        .select('height_cm')
        .eq('id', _userId)
        .maybeSingle();
    final heightCm = (profile?['height_cm'] as num?)?.toDouble();
    final bmi = heightCm == null || heightCm <= 0
        ? null
        : weightKg / ((heightCm / 100) * (heightCm / 100));

    final cleanNotes = notes?.trim();
    await _client.from('athlete_biometrics').insert({
      'user_id': _userId,
      'measured_at': measuredAt.toUtc().toIso8601String(),
      'weight_kg': weightKg,
      'body_fat_pct': bodyFatPct,
      'muscle_mass_kg': muscleMassKg,
      'bmi': bmi,
      'waist_cm': waistCm,
      'notes': (cleanNotes == null || cleanNotes.isEmpty) ? null : cleanNotes,
    });
  }

  Future<void> updateMeasurement({
    required String id,
    required DateTime measuredAt,
    required double weightKg,
    double? bodyFatPct,
    double? muscleMassKg,
    double? waistCm,
    String? notes,
  }) async {
    if (!weightKg.isFinite || weightKg <= 0 || weightKg > 500) {
      throw ArgumentError.value(weightKg, 'weightKg', 'must be > 0 and <= 500');
    }
    final cleanNotes = notes?.trim();
    final row = await _client
        .from('athlete_biometrics')
        .update({
          'measured_at': measuredAt.toUtc().toIso8601String(),
          'weight_kg': weightKg,
          'body_fat_pct': bodyFatPct,
          'muscle_mass_kg': muscleMassKg,
          'waist_cm': waistCm,
          'notes': (cleanNotes == null || cleanNotes.isEmpty)
              ? null
              : cleanNotes,
        })
        .eq('id', id)
        .eq('user_id', _userId)
        .select('id')
        .maybeSingle();
    if (row == null) throw StateError('Measurement was not found.');
  }

  Future<void> deleteMeasurement(String id) async {
    final row = await _client
        .from('athlete_biometrics')
        .delete()
        .eq('id', id)
        .eq('user_id', _userId)
        .select('id')
        .maybeSingle();
    if (row == null) throw StateError('Measurement was not found.');
  }
}
