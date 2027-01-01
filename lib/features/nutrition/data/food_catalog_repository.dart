import 'package:supabase_flutter/supabase_flutter.dart';

class FoodCatalogRepository {
  FoodCatalogRepository(this._client);

  final SupabaseClient _client;

  Future<List<Map<String, dynamic>>> search(
    String query, {
    String? category,
  }) async {
    final clean = query.trim();
    var request = _client
        .from('food_catalog')
        .select(
          'id, name, category, serving_size, calories, protein_g, carbs_g, fat_g, fiber_g, created_by',
        )
        .eq('is_active', true);

    if (category != null && category != 'all') {
      request = request.eq('category', category);
    }

    final data = clean.isEmpty
        ? await request.order('name').limit(80)
        : await request.ilike('name', '%$clean%').order('name').limit(80);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<String> createCustomFood({
    required String name,
    required String category,
    required String servingSize,
    required int calories,
    required double proteinG,
    required double carbsG,
    required double fatG,
    double fiberG = 0,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('No authenticated user.');
    if (name.trim().isEmpty) throw ArgumentError('Food name is required.');
    final row = await _client
        .from('food_catalog')
        .insert({
          'name': name.trim(),
          'category': category.trim().isEmpty ? 'meals' : category.trim(),
          'serving_size': servingSize.trim().isEmpty
              ? '100 g'
              : servingSize.trim(),
          'calories': calories,
          'protein_g': proteinG,
          'carbs_g': carbsG,
          'fat_g': fatG,
          'fiber_g': fiberG,
          'is_active': true,
          'created_by': userId,
        })
        .select('id')
        .single();
    return row['id'] as String;
  }
}
