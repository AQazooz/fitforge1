import 'package:supabase_flutter/supabase_flutter.dart';

class ProfileUnits {
  const ProfileUnits._();

  static const double cmPerInch = 2.54;
  static const double lbsPerKg = 2.2046226218;

  static double cmToInches(double cm) => cm / cmPerInch;
  static double inchesToCm(double inches) => inches * cmPerInch;

  static double kgToLbs(double kg) => kg * lbsPerKg;
  static double lbsToKg(double lbs) => lbs / lbsPerKg;

  static int calculateAge(DateTime birthDate, [DateTime? today]) {
    final now = today ?? DateTime.now();
    var age = now.year - birthDate.year;
    final hasHadBirthday =
        now.month > birthDate.month ||
        (now.month == birthDate.month && now.day >= birthDate.day);
    if (!hasHadBirthday) age--;
    return age < 0 ? 0 : age;
  }
}

class ProfileValidator {
  const ProfileValidator._();

  static const allowedSexValues = {
    'male',
    'female',
    'other',
    'prefer_not_to_say',
  };
  static const allowedUnitSystems = {'metric', 'imperial'};
  static const allowedTrainingLevels = {'beginner', 'intermediate', 'advanced'};
  static const allowedGoals = {
    'muscle_gain',
    'fat_loss',
    'recomposition',
    'maintenance',
    'performance',
  };

  static String? validateDisplayName(String? value) {
    final clean = value?.trim() ?? '';
    if (clean.isEmpty) return 'Enter your name';
    if (clean.length > 80) return 'Name must be 80 characters or fewer';
    return null;
  }

  static String? validateHeight(String? value, {required String unitSystem}) {
    final parsed = double.tryParse((value ?? '').trim());
    if (unitSystem == 'imperial') {
      if (parsed == null || parsed < 39 || parsed > 98) {
        return 'Enter a valid height (39–98 in)';
      }
      return null;
    }
    if (parsed == null || parsed < 100 || parsed > 250) {
      return 'Enter a valid height (100–250 cm)';
    }
    return null;
  }

  static String? validateOptionalWeight(
    String? value, {
    required String unitSystem,
  }) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) return null;
    final parsed = double.tryParse(clean);
    if (unitSystem == 'imperial') {
      if (parsed == null || parsed < 55 || parsed > 770) {
        return 'Enter a valid weight (55–770 lb)';
      }
      return null;
    }
    if (parsed == null || parsed < 25 || parsed > 350) {
      return 'Enter a valid weight (25–350 kg)';
    }
    return null;
  }

  static String? validateAvatarUrl(String? value) {
    final clean = (value ?? '').trim();
    if (clean.isEmpty) return null;
    final uri = Uri.tryParse(clean);
    if (uri == null ||
        !uri.hasAuthority ||
        (uri.scheme != 'https' && uri.scheme != 'http')) {
      return 'Enter a valid http(s) image URL';
    }
    return null;
  }
}

class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<Map<String, dynamic>?> getCurrentProfile() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return null;

    return _client
        .from('users_profiles')
        .select(
          'id, display_name, avatar_url, date_of_birth, sex, height_cm, unit_system, training_level, goal',
        )
        .eq('id', userId)
        .maybeSingle();
  }

  /// A row alone is not enough to consider onboarding complete: the database
  /// permits nullable profile fields for gradual profile edits.
  Future<bool> hasCurrentProfile() async {
    final profile = await getCurrentProfile();
    if (profile == null) return false;

    final displayName = profile['display_name'] as String?;
    final heightCm = profile['height_cm'] as num?;
    return displayName != null &&
        displayName.trim().isNotEmpty &&
        heightCm != null &&
        heightCm > 0;
  }

  Future<void> upsertProfile({
    required String displayName,
    required DateTime? dateOfBirth,
    required String? sex,
    required double? heightCm,
    required String unitSystem,
    required String trainingLevel,
    required String goal,
    String? avatarUrl,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw StateError('No authenticated user.');
    }

    final cleanName = displayName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Display name is required.');
    }
    if (heightCm != null &&
        (!heightCm.isFinite || heightCm <= 0 || heightCm > 300)) {
      throw ArgumentError.value(
        heightCm,
        'heightCm',
        'must be between 1 and 300',
      );
    }
    if (sex != null && !ProfileValidator.allowedSexValues.contains(sex)) {
      throw ArgumentError.value(sex, 'sex', 'invalid sex value');
    }
    if (!ProfileValidator.allowedUnitSystems.contains(unitSystem)) {
      throw ArgumentError.value(
        unitSystem,
        'unitSystem',
        'invalid unit system',
      );
    }
    if (!ProfileValidator.allowedTrainingLevels.contains(trainingLevel)) {
      throw ArgumentError.value(
        trainingLevel,
        'trainingLevel',
        'invalid training level',
      );
    }
    if (!ProfileValidator.allowedGoals.contains(goal)) {
      throw ArgumentError.value(goal, 'goal', 'invalid goal');
    }

    final cleanAvatar = avatarUrl?.trim();
    if (cleanAvatar != null && cleanAvatar.isNotEmpty) {
      final avatarError = ProfileValidator.validateAvatarUrl(cleanAvatar);
      if (avatarError != null) {
        throw ArgumentError.value(avatarUrl, 'avatarUrl', avatarError);
      }
    }

    await _client.from('users_profiles').upsert({
      'id': userId,
      'display_name': cleanName,
      'avatar_url': (cleanAvatar == null || cleanAvatar.isEmpty)
          ? null
          : cleanAvatar,
      'date_of_birth': dateOfBirth?.toIso8601String().split('T').first,
      'sex': sex,
      'height_cm': heightCm,
      'unit_system': unitSystem,
      'training_level': trainingLevel,
      'goal': goal,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
