import 'package:flutter/material.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../core/config/supabase_config.dart';
import '../data/nutrition_intelligence.dart';
import '../data/nutrition_repository.dart';

class NutritionCoachPage extends StatefulWidget {
  const NutritionCoachPage({super.key});

  @override
  State<NutritionCoachPage> createState() => _NutritionCoachPageState();
}

class _CoachBundle {
  const _CoachBundle({required this.recommendation, this.adaptive});

  final NutritionRecommendation recommendation;
  final AdaptiveNutritionReview? adaptive;
}

class _NutritionCoachPageState extends State<NutritionCoachPage> {
  NutritionRepository? _repository;
  late Future<_CoachBundle> _bundle;

  @override
  void initState() {
    super.initState();
    final client = SupabaseConfig.client;
    if (client != null) {
      _repository = NutritionRepository(client);
      _bundle = _buildRecommendation();
    } else {
      _bundle = Future.error(StateError('Supabase is not configured.'));
    }
  }

  Future<_CoachBundle> _buildRecommendation() async {
    final repo = _repository;
    if (repo == null) throw StateError('Supabase is not configured.');
    final context = await repo.loadNutritionContext();
    final profile = context['profile'] as Map<String, dynamic>;
    final recommendation = NutritionIntelligence.calculate(
      profile: profile,
      biometrics: context['biometrics'] as Map<String, dynamic>?,
    );
    AdaptiveNutritionReview? adaptive;
    try {
      final history = await repo.loadAdaptiveHistory();
      final current =
          (history['currentTarget'] as num?)?.toInt() ??
          recommendation.calories;
      adaptive = NutritionIntelligence.adaptiveReview(
        goal: '${profile['goal'] ?? 'maintenance'}',
        currentTargetCalories: current,
        biometricsDesc: history['biometrics'] as List<Map<String, dynamic>>,
        recentLogs: history['logs'] as List<Map<String, dynamic>>,
      );
    } catch (_) {
      // Optional when user has fewer than 2 body weight records.
    }
    return _CoachBundle(recommendation: recommendation, adaptive: adaptive);
  }

  Future<void> _apply(NutritionRecommendation recommendation) async {
    final repo = _repository;
    if (repo == null) return;
    try {
      await repo.saveTarget(
        effectiveFrom: DateTime.now(),
        calories: recommendation.calories,
        proteinG: recommendation.proteinG,
        carbsG: recommendation.carbsG,
        fatG: recommendation.fatG,
        fiberG: recommendation.fiberG,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Daily nutrition target saved.')),
      );
      Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save target: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.smartCoachTitle)),
      body: FutureBuilder<_CoachBundle>(
        future: _bundle,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: FilledButton(
                onPressed: () =>
                    setState(() => _bundle = _buildRecommendation()),
                child: Text(strings.retry),
              ),
            );
          }
          final bundle = snapshot.data!;
          final recommendation = bundle.recommendation;
          final adaptive = bundle.adaptive;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                strings.isArabic
                    ? 'هدفك الغذائي المقترح'
                    : 'Your starting nutrition target',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                strings.isArabic
                    ? 'تقدير ذكي بناءً على ملفك الرياضي وآخر قياس للوزن.'
                    : 'An estimate based on your FitForge profile and latest body measurement. Review it and adjust it when needed.',
              ),
              if (adaptive != null) ...[
                const SizedBox(height: 16),
                Card(
                  color: FitForgeColors.surfaceStrong,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              strings.adaptiveReviewTitle,
                              style: const TextStyle(
                                color: FitForgeColors.lime,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text('${adaptive.suggestedCalories} kcal'),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(adaptive.summary),
                        const SizedBox(height: 8),
                        Text(
                          '${strings.isArabic ? 'تغير الوزن' : 'Weight change'}: ${adaptive.weightDeltaKg >= 0 ? '+' : ''}${adaptive.weightDeltaKg.toStringAsFixed(1)} kg • ${strings.isArabic ? 'متوسط السعرات' : 'Avg intake'}: ${adaptive.averageLoggedCalories} kcal',
                          style: const TextStyle(
                            fontSize: 12,
                            color: FitForgeColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _TargetCard(
                label: 'Calories',
                value: '${recommendation.calories} kcal',
              ),
              _TargetCard(
                label: 'Protein',
                value: '${recommendation.proteinG.toStringAsFixed(0)} g',
              ),
              _TargetCard(
                label: 'Carbs',
                value: '${recommendation.carbsG.toStringAsFixed(0)} g',
              ),
              _TargetCard(
                label: 'Fat',
                value: '${recommendation.fatG.toStringAsFixed(0)} g',
              ),
              _TargetCard(
                label: 'Fiber',
                value: '${recommendation.fiberG.toStringAsFixed(0)} g',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(recommendation.method),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _apply(recommendation),
                icon: const Icon(Icons.check),
                label: const Text('Use these targets'),
              ),
              const SizedBox(height: 8),
              const Text(
                'FitForge treats these values as a starting estimate, not a medical prescription.',
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(label),
      trailing: Text(
        value,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
      ),
    ),
  );
}
