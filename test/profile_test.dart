import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:fitforge/app/fitforge_theme.dart';
import 'package:fitforge/features/profile/data/profile_repository.dart';
import 'package:fitforge/features/profile/presentation/profile_providers.dart';
import 'package:fitforge/features/profile/presentation/profile_setup_page.dart';

void main() {
  test(
    'ProfileUnits converts height, weight, and calculates age accurately',
    () {
      expect(ProfileUnits.inchesToCm(70), closeTo(177.8, 0.01));
      expect(ProfileUnits.cmToInches(177.8), closeTo(70.0, 0.01));
      expect(ProfileUnits.lbsToKg(220.46226218), closeTo(100.0, 0.01));
      expect(ProfileUnits.kgToLbs(100.0), closeTo(220.46, 0.01));

      final today = DateTime(2026, 8, 28);
      expect(ProfileUnits.calculateAge(DateTime(1996, 8, 28), today), 30);
      expect(ProfileUnits.calculateAge(DateTime(1996, 8, 29), today), 29);
    },
  );

  test(
    'ProfileValidator validates name, units-aware height, weight, and avatar URL',
    () {
      expect(ProfileValidator.validateDisplayName('  '), isNotNull);
      expect(ProfileValidator.validateDisplayName('Aziz'), isNull);

      expect(
        ProfileValidator.validateHeight('175', unitSystem: 'metric'),
        isNull,
      );
      expect(
        ProfileValidator.validateHeight('80', unitSystem: 'metric'),
        isNotNull,
      );
      expect(
        ProfileValidator.validateHeight('69', unitSystem: 'imperial'),
        isNull,
      );
      expect(
        ProfileValidator.validateHeight('175', unitSystem: 'imperial'),
        isNotNull,
      );

      expect(
        ProfileValidator.validateOptionalWeight('', unitSystem: 'metric'),
        isNull,
      );
      expect(
        ProfileValidator.validateOptionalWeight('78.5', unitSystem: 'metric'),
        isNull,
      );
      expect(
        ProfileValidator.validateOptionalWeight('10', unitSystem: 'metric'),
        isNotNull,
      );
      expect(
        ProfileValidator.validateOptionalWeight('170', unitSystem: 'imperial'),
        isNull,
      );

      expect(ProfileValidator.validateAvatarUrl(''), isNull);
      expect(
        ProfileValidator.validateAvatarUrl('https://example.com/avatar.png'),
        isNull,
      );
      expect(
        ProfileValidator.validateAvatarUrl('ftp://bad.example/a.png'),
        isNotNull,
      );
    },
  );

  test(
    'ProfileRepository rejects unauthenticated and invalid writes',
    () async {
      final client = SupabaseClient('https://example.supabase.co', 'test-key');
      final repo = ProfileRepository(client);

      expect(await repo.getCurrentProfile(), isNull);
      expect(await repo.hasCurrentProfile(), isFalse);
      await expectLater(
        repo.upsertProfile(
          displayName: 'Aziz',
          dateOfBirth: null,
          sex: 'male',
          heightCm: 175,
          unitSystem: 'metric',
          trainingLevel: 'beginner',
          goal: 'muscle_gain',
        ),
        throwsA(isA<StateError>()),
      );
    },
  );

  testWidgets('ProfileSetupPage validates inputs and switches unit labels', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [profileRepositoryProvider.overrideWithValue(null)],
        child: MaterialApp(
          theme: FitForgeTheme.dark,
          home: const ProfileSetupPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Height (cm)'), findsOneWidget);
    expect(find.text('Current weight (kg, optional)'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    expect(find.text('Enter your name'), findsOneWidget);
    expect(find.text('Enter a valid height (100–250 cm)'), findsOneWidget);

    await tester.ensureVisible(find.text('Metric (kg / cm)'));
    await tester.tap(find.text('Metric (kg / cm)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Imperial (lb / in)').last);
    await tester.pumpAndSettle();

    expect(find.text('Height (in)'), findsOneWidget);
    expect(find.text('Current weight (lb, optional)'), findsOneWidget);
  });

  testWidgets(
    'ProfileSetupPage shows error state and retry when unconfigured in edit mode',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [profileRepositoryProvider.overrideWithValue(null)],
          child: MaterialApp(
            theme: FitForgeTheme.dark,
            home: const ProfileSetupPage(editing: true),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Could not load profile'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    },
  );
}
