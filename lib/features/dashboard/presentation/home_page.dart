import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../app/locale_provider.dart';
import '../../../app/studio_widgets.dart';
import '../../../app/transitions.dart';
import '../../../core/config/supabase_config.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../auth/presentation/auth_shell.dart';
import '../../nutrition/data/nutrition_repository.dart';
import '../data/dashboard_repository.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository?>((ref) {
  final client = SupabaseConfig.client;
  return client == null ? null : DashboardRepository(client);
});
final dashboardSnapshotProvider = FutureProvider<DashboardSnapshot>((ref) {
  final repo = ref.watch(dashboardRepositoryProvider);
  if (repo == null) {
    throw StateError('Supabase is not configured.');
  }
  return repo.loadSnapshot();
});

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snapshot = ref.watch(dashboardSnapshotProvider);
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 76,
        title: const FitForgeLogo(compact: true),
        actions: [
          IconButton(
            tooltip: strings.toggleLanguageTooltip,
            onPressed: () => ref.read(localeProvider.notifier).toggle(),
            icon: const Icon(Icons.language_rounded),
          ),
          IconButton(
            tooltip: strings.profileTooltip,
            onPressed: () => context.push('/profile'),
            icon: const Icon(Icons.person_outline_rounded),
          ),
          IconButton(
            tooltip: strings.progressNav,
            onPressed: () => context.push('/progress'),
            icon: const Icon(Icons.insights_rounded),
          ),
          PopupMenuButton<String>(
            tooltip: strings.moreTooltip,
            onSelected: (route) async {
              if (route == 'logout') {
                await ref.read(authControllerProvider).signOut();
                if (context.mounted) context.go('/login');
              } else if (context.mounted) {
                context.push(route);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: '/profile',
                child: Text(strings.editProfile),
              ),
              PopupMenuItem(
                value: '/biometrics',
                child: Text(strings.bodyMetrics),
              ),
              PopupMenuItem(value: '/foods', child: Text(strings.foodDatabase)),
              PopupMenuItem(
                value: '/nutrition-coach',
                child: Text(strings.smartCoachTitle),
              ),
              PopupMenuItem(value: '/settings', child: Text(strings.settings)),
              const PopupMenuDivider(),
              PopupMenuItem(value: 'logout', child: Text(strings.signOut)),
            ],
          ),
          const SizedBox(width: 12),
        ],
      ),
      extendBody: true,
      body: snapshot.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton.icon(
            onPressed: () => ref.invalidate(dashboardSnapshotProvider),
            icon: const Icon(Icons.refresh),
            label: Text(strings.tryAgain),
          ),
        ),
        data: (data) => RefreshIndicator(
          onRefresh: () => ref.refresh(dashboardSnapshotProvider.future),
          child: _Dashboard(
            snapshot: data,
            strings: strings,
            onQuickWater: () async {
              final client = SupabaseConfig.client;
              if (client == null) {
                context.push('/nutrition');
                return;
              }
              await NutritionRepository(
                client,
              ).addWater(day: DateTime.now(), amountMl: 250);
              ref.invalidate(dashboardSnapshotProvider);
            },
          ),
        ),
      ),
      bottomNavigationBar: MediaQuery.sizeOf(context).width < 700
          ? FitForgeFloatingNavDock(
              selectedIndex: 0,
              onSelected: (index) {
                const routes = [
                  '/home',
                  '/workouts',
                  '/nutrition',
                  '/progress',
                  '/profile',
                ];
                if (index > 0) context.push(routes[index]);
              },
              items: [
                FitForgeDockItem(
                  icon: Icons.grid_view_rounded,
                  label: strings.homeNav,
                ),
                FitForgeDockItem(
                  icon: Icons.fitness_center_rounded,
                  label: strings.trainNav,
                ),
                FitForgeDockItem(
                  icon: Icons.restaurant_rounded,
                  label: strings.nutritionNav,
                ),
                FitForgeDockItem(
                  icon: Icons.insights_rounded,
                  label: strings.progressNav,
                ),
                FitForgeDockItem(
                  icon: Icons.person_rounded,
                  label: strings.profileTooltip,
                ),
              ],
            )
          : null,
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({
    required this.snapshot,
    required this.strings,
    required this.onQuickWater,
  });
  final DashboardSnapshot snapshot;
  final AppStrings strings;
  final VoidCallback onQuickWater;

  @override
  Widget build(BuildContext context) {
    final profile = snapshot.profile;
    final name = (profile?['display_name'] as String?)?.trim();
    final ar = strings.isArabic;
    final weightVal = snapshot.latestBiometrics?['weight_kg'];
    final weightText = weightVal == null
        ? (ar ? 'أضف الوزن' : 'Log weight')
        : '${(weightVal is num ? weightVal.toDouble() : double.tryParse('$weightVal') ?? 0).toStringAsFixed(1)} kg';
    final planTitle = (snapshot.activePlanName?.trim().isNotEmpty ?? false)
        ? snapshot.activePlanName!
        : (ar ? 'يوم الدفع • Push Day' : 'Push Day');

    final bentoStack = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FitForgeAnimatedEntrance(
          delayMs: 60,
          child: FitForgeQuickLogChipRow(
            actions: [
              FitForgeQuickChipAction(
                icon: Icons.restaurant_rounded,
                label: ar ? '+ وجبة سريعة' : '+ Quick meal',
                accent: FitForgeColors.coral,
                onTap: () => context.push('/nutrition'),
              ),
              FitForgeQuickChipAction(
                icon: Icons.water_drop_rounded,
                label: '+250 ml',
                accent: FitForgeColors.mint,
                onTap: onQuickWater,
              ),
              FitForgeQuickChipAction(
                icon: Icons.monitor_weight_outlined,
                label: ar ? 'تحديث الوزن' : 'Update weight',
                accent: FitForgeColors.lime,
                onTap: () => context.push('/biometrics'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        FitForgeAnimatedEntrance(
          delayMs: 100,
          child: FitForgeNutritionHydrationBento(
            nutritionTitle: strings.nutritionNav,
            caloriesText: '${snapshot.todayCalories}',
            caloriesTargetText: ar
                ? '/ ${snapshot.calorieTarget} سعرة'
                : '/ ${snapshot.calorieTarget} kcal',
            calorieProgress: snapshot.calorieTarget <= 0
                ? 0
                : snapshot.todayCalories / snapshot.calorieTarget,
            macroSummary:
                'P ${snapshot.todayProteinG.toStringAsFixed(0)}g • C ${snapshot.todayCarbsG.toStringAsFixed(0)}g • F ${snapshot.todayFatG.toStringAsFixed(0)}g',
            hydrationTitle: ar ? 'الترطيب' : 'Hydration',
            waterText: '${snapshot.todayWaterMl} ml',
            waterTargetText: '/ 2500 ml',
            waterProgress: snapshot.todayWaterMl / 2500,
            quickWaterLabel: '+250 ml',
            onTapNutrition: () => context.push('/nutrition'),
            onTapHydration: () => context.push('/nutrition'),
            onAddWater: onQuickWater,
          ),
        ),
        const SizedBox(height: 12),
        FitForgeAnimatedEntrance(
          delayMs: 140,
          child: FitForgeConsistencyHeatmapCard(
            title: strings.progressNav,
            sessionsBadge: ar
                ? '${snapshot.completedSessions} جلسات'
                : '${snapshot.completedSessions} sessions',
            windowLabel: ar ? 'آخر 14 يوم' : 'Last 14 days',
            adherenceLabel: ar
                ? 'نشاط مستمر'
                : '${snapshot.completedSessions} logged',
            activeDays: snapshot.heatmapDays.length == 14
                ? snapshot.heatmapDays
                : const [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
            onTap: () => context.push('/progress'),
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(wide ? 48 : 20, 14, wide ? 48 : 20, 108),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FitForgeAnimatedEntrance(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.goalBadge(profile?['goal'] as String?),
                              style: TextStyle(
                                color: FitForgeColors.lime,
                                fontWeight: FontWeight.w800,
                                letterSpacing: ar ? 0 : 1.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              strings.heroGreeting(name),
                              style: Theme.of(context).textTheme.headlineMedium
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              strings.heroSubtitle,
                              style: const TextStyle(
                                color: FitForgeColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    FitForgeAnimatedEntrance(
                      delayMs: 30,
                      child: FitForgeCommandWorkoutCard(
                        planLabel: strings.trainingPlanTitle,
                        planBadge: ar
                            ? '${snapshot.planCount} خطط'
                            : '${snapshot.planCount} plans',
                        planTitle: planTitle,
                        durationLabel: ar ? 'خطة نشطة' : 'Active split',
                        weightLabel: weightText,
                        startButtonLabel: strings.startWorkout,
                        exercises: ar
                            ? const [
                                FitForgeExerciseMini(
                                  name: 'صدر مستوي',
                                  scheme: '4×8',
                                ),
                                FitForgeExerciseMini(
                                  name: 'أكتاف دمبل',
                                  scheme: '3×10',
                                ),
                                FitForgeExerciseMini(
                                  name: 'ترايسبس حبل',
                                  scheme: '3×12',
                                ),
                              ]
                            : const [
                                FitForgeExerciseMini(
                                  name: 'Bench Press',
                                  scheme: '4×8',
                                ),
                                FitForgeExerciseMini(
                                  name: 'DB Shoulder',
                                  scheme: '3×10',
                                ),
                                FitForgeExerciseMini(
                                  name: 'Rope Pushdown',
                                  scheme: '3×12',
                                ),
                              ],
                        onStartWorkout: () => context.push('/workouts'),
                        onTapCard: () => context.push('/workouts'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(flex: 6, child: bentoStack),
                          const SizedBox(width: 24),
                          Expanded(
                            flex: 5,
                            child: Column(
                              children: [
                                FitForgeAnimatedEntrance(
                                  delayMs: 120,
                                  child: _Metrics(
                                    data: snapshot.latestBiometrics,
                                    strings: strings,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                FitForgeAnimatedEntrance(
                                  delayMs: 160,
                                  child: _Actions(strings: strings),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    else ...[
                      bentoStack,
                      const SizedBox(height: 20),
                      FitForgeAnimatedEntrance(
                        delayMs: 180,
                        child: _Metrics(
                          data: snapshot.latestBiometrics,
                          strings: strings,
                        ),
                      ),
                      const SizedBox(height: 20),
                      FitForgeAnimatedEntrance(
                        delayMs: 210,
                        child: _Actions(strings: strings),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.data, required this.strings});
  final Map<String, dynamic>? data;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Heading(
        title: strings.bodySnapshot,
        subtitle: strings.bodySnapshotSubtitle,
      ),
      const SizedBox(height: 14),
      if (data == null)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.monitor_weight_outlined,
                  size: 36,
                  color: FitForgeColors.lime,
                ),
                const SizedBox(height: 12),
                Text(
                  strings.noMeasurementsTitle,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  strings.noMeasurementsSubtitle,
                  style: const TextStyle(color: FitForgeColors.muted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => context.push('/biometrics'),
                  child: Text(strings.addMeasurement),
                ),
              ],
            ),
          ),
        )
      else
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 1.65,
          children: [
            _Metric(
              icon: Icons.monitor_weight_outlined,
              label: strings.weightLabel,
              value: _number(data!['weight_kg'], ' kg'),
            ),
            _Metric(
              icon: Icons.percent_rounded,
              label: strings.bodyFatLabel,
              value: _number(data!['body_fat_pct'], '%'),
            ),
            _Metric(
              icon: Icons.fitness_center_rounded,
              label: strings.muscleLabel,
              value: _number(data!['muscle_mass_kg'], ' kg'),
            ),
            _Metric(
              icon: Icons.speed_rounded,
              label: strings.bmiLabel,
              value: _number(data!['bmi'], ''),
            ),
          ],
        ),
    ],
  );

  static String _number(dynamic value, String suffix) {
    if (value == null) return '—';
    final number = value is num ? value.toDouble() : double.tryParse('$value');
    return number == null ? '—' : '${number.toStringAsFixed(1)}$suffix';
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.strings});
  final AppStrings strings;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Heading(
        title: strings.quickAccess,
        subtitle: strings.quickAccessSubtitle,
      ),
      const SizedBox(height: 14),
      _Action(
        icon: Icons.fitness_center_rounded,
        title: strings.trainingPlanTitle,
        subtitle: strings.trainingPlanSubtitle,
        route: '/workouts',
      ),
      const SizedBox(height: 10),
      _Action(
        icon: Icons.restaurant_rounded,
        title: strings.nutritionNav,
        subtitle: strings.nutritionSubtitle,
        route: '/nutrition',
      ),
      const SizedBox(height: 10),
      _Action(
        icon: Icons.auto_awesome_rounded,
        title: strings.smartCoachTitle,
        subtitle: strings.smartCoachSubtitle,
        route: '/nutrition-coach',
      ),
      const SizedBox(height: 10),
      _Action(
        icon: Icons.insights_rounded,
        title: strings.progressNav,
        subtitle: strings.progressSubtitle,
        route: '/progress',
      ),
    ],
  );
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.subtitle});
  final String title;
  final String subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 3),
      Text(subtitle, style: const TextStyle(color: FitForgeColors.muted)),
    ],
  );
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: FitForgeColors.lime),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: FitForgeColors.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
        ],
      ),
    ),
  );
}

class _Action extends StatelessWidget {
  const _Action({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final String route;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xFF1A2825),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(icon, color: FitForgeColors.mint),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: FitForgeColors.muted),
      ),
      trailing: const Icon(Icons.arrow_forward_rounded),
      onTap: () => context.push(route),
    ),
  );
}
