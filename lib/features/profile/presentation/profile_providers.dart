import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/supabase_config.dart';
import '../data/profile_repository.dart';

final profileRepositoryProvider = Provider<ProfileRepository?>((ref) {
  final client = SupabaseConfig.client;
  return client == null ? null : ProfileRepository(client);
});

final currentProfileProvider = FutureProvider<Map<String, dynamic>?>((ref) {
  final repository = ref.watch(profileRepositoryProvider);
  if (repository == null) return Future.value(null);
  return repository.getCurrentProfile();
});

final unitSystemProvider = Provider<String>((ref) {
  final profile = ref.watch(currentProfileProvider).value;
  return '${profile?['unit_system'] ?? 'metric'}';
});
