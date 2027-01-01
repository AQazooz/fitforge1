import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/studio_widgets.dart';
import '../../../app/transitions.dart';
import '../../../app/unit_converter.dart';
import '../../workouts/data/workout_repository.dart';

class DemoPreviewPage extends StatefulWidget {
  const DemoPreviewPage({super.key, this.arabic, this.onToggleLanguage});

  final bool? arabic;
  final VoidCallback? onToggleLanguage;

  @override
  State<DemoPreviewPage> createState() => _DemoPreviewPageState();
}

class _DemoMeal {
  const _DemoMeal({
    required this.name,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final String name;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
}

class _DemoPlan {
  const _DemoPlan({
    required this.name,
    required this.daysPerWeek,
    required this.focus,
  });

  final String name;
  final int daysPerWeek;
  final String focus;
}

class _DemoExercise {
  _DemoExercise({
    required this.name,
    required this.weightKg,
    required this.reps,
  });

  final String name;
  double weightKg;
  int reps;
  String setType = 'working';
  bool done = false;
}

class _DemoPreviewPageState extends State<DemoPreviewPage> {
  int _selectedIndex = 0;
  bool _localArabic = true;

  // Shared live interactive demo state across tabs
  String _athleteNameAr = 'أليكس';
  String _athleteNameEn = 'Alex';
  double _heightCm = 178;
  double _weightKg = 76.4;
  String _goal = 'muscle_gain';
  String _unitSystem = 'metric';

  final List<_DemoPlan> _plans = [
    const _DemoPlan(
      name: 'Forge Strong',
      daysPerWeek: 4,
      focus: 'Push / Pull / Upper / Lower',
    ),
  ];
  final List<_DemoExercise> _sessionExercises = [
    _DemoExercise(name: 'Barbell Bench Press', weightKg: 82.5, reps: 10),
  ];
  int _completedSessions = 12;
  double _monthlyVolumeKg = 18420;

  final List<_DemoMeal> _meals = [
    const _DemoMeal(
      name: 'Greek yogurt',
      calories: 320,
      protein: 24,
      carbs: 32,
      fat: 8,
    ),
    const _DemoMeal(
      name: 'Chicken bowl',
      calories: 920,
      protein: 72,
      carbs: 102,
      fat: 24,
    ),
    const _DemoMeal(
      name: 'Oats & berries',
      calories: 600,
      protein: 32,
      carbs: 76,
      fat: 22,
    ),
  ];
  bool _copiedYesterday = false;
  int _waterMl = 1500;

  bool get _arabic => widget.arabic ?? _localArabic;

  DemoStrings get _strings => DemoStrings(_arabic);

  int get _totalCalories => _meals.fold(0, (s, m) => s + m.calories);

  void _toggleLanguage() {
    if (widget.onToggleLanguage != null) {
      widget.onToggleLanguage!();
    } else {
      setState(() => _localArabic = !_localArabic);
    }
  }

  void _select(int index) => setState(() => _selectedIndex = index);

  void _addPlan(_DemoPlan plan) => setState(() => _plans.insert(0, plan));

  void _addExerciseToSession(_DemoExercise exercise) =>
      setState(() => _sessionExercises.add(exercise));

  void _completeDemoSession() {
    final addedVol = _sessionExercises.fold<double>(
      0,
      (sum, ex) => sum + (ex.weightKg * ex.reps),
    );
    setState(() {
      _completedSessions++;
      _monthlyVolumeKg += addedVol;
      for (final ex in _sessionExercises) {
        ex.done = false;
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _arabic
              ? 'تم تسجيل الجلسة في التقدّم (+${addedVol.toStringAsFixed(0)} كغ)!'
              : 'Session logged to Progress (+${addedVol.toStringAsFixed(0)} kg)!',
        ),
      ),
    );
  }

  void _addMeal(_DemoMeal meal) => setState(() => _meals.add(meal));

  void _removeMeal(int index) => setState(() => _meals.removeAt(index));

  void _copyYesterdayMeal() {
    if (_copiedYesterday) return;
    setState(() {
      _copiedYesterday = true;
      _meals.add(
        const _DemoMeal(
          name: 'Whey shake',
          calories: 420,
          protein: 34,
          carbs: 35,
          fat: 14,
        ),
      );
    });
  }

  void _addWater(int ml) => setState(() => _waterMl += ml);

  void _updateWeight(double nextKg) => setState(() => _weightKg = nextKg);

  void _updateProfile({
    required String name,
    required double heightCm,
    required String goal,
    required String unitSystem,
  }) {
    setState(() {
      if (_arabic) {
        _athleteNameAr = name;
      } else {
        _athleteNameEn = name;
      }
      _heightCm = heightCm;
      _goal = goal;
      _unitSystem = unitSystem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactAppBar = screenWidth < 460;
    final router = GoRouter.maybeOf(context);

    return Directionality(
      textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        extendBody: screenWidth < 900,
        appBar: AppBar(
          leading: router == null
              ? null
              : IconButton(
                  tooltip: _strings.backToSignIn,
                  onPressed: () => router.go('/login'),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
          titleSpacing: router == null ? null : 4,
          title: Text(_strings.demoTitle, overflow: TextOverflow.ellipsis),
          actions: [
            Semantics(
              button: true,
              label: _strings.languageTooltip,
              child: IconButton(
                tooltip: _strings.languageTooltip,
                onPressed: _toggleLanguage,
                icon: const Icon(Icons.language_rounded),
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 14),
              child: Center(
                child: Semantics(
                  label: _strings.previewMode,
                  child: Chip(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    labelPadding: const EdgeInsetsDirectional.only(
                      start: 4,
                      end: 6,
                    ),
                    avatar: const Icon(Icons.science_outlined, size: 16),
                    label: Text(
                      compactAppBar
                          ? _strings.previewModeCompact
                          : _strings.previewMode,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final animatedBody = AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.025),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey('demo-tab-$_selectedIndex-$_arabic'),
                child: _page,
              ),
            );
            final content = Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 860 : 1180),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    wide ? 40 : 16,
                    12,
                    wide ? 40 : 16,
                    32,
                  ),
                  child: animatedBody,
                ),
              ),
            );
            return wide
                ? Row(
                    children: [
                      NavigationRail(
                        minWidth: 96,
                        selectedIndex: _selectedIndex,
                        onDestinationSelected: _select,
                        labelType: NavigationRailLabelType.all,
                        destinations: _railDestinations,
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: content),
                    ],
                  )
                : content;
          },
        ),
        bottomNavigationBar: screenWidth < 900
            ? FitForgeFloatingNavDock(
                selectedIndex: _selectedIndex,
                onSelected: _select,
                items: _dockItems,
              )
            : null,
      ),
    );
  }

  List<FitForgeDockItem> get _dockItems => [
    FitForgeDockItem(icon: Icons.grid_view_rounded, label: _strings.home),
    FitForgeDockItem(icon: Icons.fitness_center_rounded, label: _strings.train),
    FitForgeDockItem(icon: Icons.restaurant_rounded, label: _strings.nutrition),
    FitForgeDockItem(icon: Icons.insights_rounded, label: _strings.progress),
    FitForgeDockItem(icon: Icons.person_rounded, label: _strings.profileNav),
  ];

  List<NavigationRailDestination> get _railDestinations => [
    NavigationRailDestination(
      icon: const Icon(Icons.grid_view_rounded),
      label: Text(_strings.home),
    ),
    NavigationRailDestination(
      icon: const Icon(Icons.fitness_center_rounded),
      label: Text(_strings.train),
    ),
    NavigationRailDestination(
      icon: const Icon(Icons.restaurant_rounded),
      label: Text(_strings.nutrition),
    ),
    NavigationRailDestination(
      icon: const Icon(Icons.insights_rounded),
      label: Text(_strings.progress),
    ),
    NavigationRailDestination(
      icon: const Icon(Icons.person_rounded),
      label: Text(_strings.profileNav),
    ),
  ];

  Widget get _page => switch (_selectedIndex) {
    0 => _DemoHome(
      strings: _strings,
      athleteName: _arabic ? _athleteNameAr : _athleteNameEn,
      activePlanName: _plans.isEmpty
          ? (_arabic ? 'Push Day • يوم الدفع' : 'Push Day')
          : _plans.first.name,
      planCount: _plans.length,
      totalCalories: _totalCalories,
      totalProteinG: _meals.fold<double>(0, (s, m) => s + m.protein),
      totalCarbsG: _meals.fold<double>(0, (s, m) => s + m.carbs),
      totalFatG: _meals.fold<double>(0, (s, m) => s + m.fat),
      waterMl: _waterMl,
      completedSessions: _completedSessions,
      weightKg: _weightKg,
      unitSystem: _unitSystem,
      onAddWater: () => _addWater(250),
      onQuickAddMeal: _addMeal,
      onQuickUpdateWeight: _updateWeight,
      onNavigateTab: _select,
    ),
    1 => _DemoWorkouts(
      strings: _strings,
      plans: _plans,
      exercises: _sessionExercises,
      unitSystem: _unitSystem,
      onAddPlan: _addPlan,
      onAddExercise: _addExerciseToSession,
      onCompleteSession: _completeDemoSession,
      onStateChanged: () => setState(() {}),
    ),
    2 => _DemoNutrition(
      strings: _strings,
      meals: _meals,
      copiedYesterday: _copiedYesterday,
      waterMl: _waterMl,
      onCopyYesterday: _copyYesterdayMeal,
      onAddMeal: _addMeal,
      onRemoveMeal: _removeMeal,
      onAddWater: _addWater,
    ),
    3 => _DemoProgress(
      strings: _strings,
      completedSessions: _completedSessions,
      monthlyVolumeKg: _monthlyVolumeKg,
      unitSystem: _unitSystem,
      onTapQuickTrain: () => _select(1),
    ),
    _ => _DemoProfile(
      strings: _strings,
      athleteName: _arabic ? _athleteNameAr : _athleteNameEn,
      heightCm: _heightCm,
      weightKg: _weightKg,
      goal: _goal,
      unitSystem: _unitSystem,
      onUpdateWeight: _updateWeight,
      onUpdateProfile: _updateProfile,
    ),
  };
}

class DemoStrings {
  const DemoStrings(this.arabic);
  final bool arabic;

  String get demoTitle => arabic ? 'معاينة FitForge' : 'FitForge demo';
  String get previewMode => arabic ? 'وضع المعاينة' : 'Preview mode';
  String get previewModeCompact => arabic ? 'معاينة' : 'Preview';
  String get backToSignIn =>
      arabic ? 'العودة لتسجيل الدخول' : 'Back to sign in';
  String get languageTooltip =>
      arabic ? 'التبديل إلى الإنجليزية' : 'التبديل إلى العربية';
  String get home => arabic ? 'الرئيسية' : 'Home';
  String get train => arabic ? 'التدريب' : 'Train';
  String get nutrition => arabic ? 'التغذية' : 'Nutrition';
  String get progress => arabic ? 'التقدم' : 'Progress';
  String get profileNav => arabic ? 'حسابي' : 'Profile';
}

class _DemoHome extends StatelessWidget {
  const _DemoHome({
    required this.strings,
    required this.athleteName,
    required this.activePlanName,
    required this.planCount,
    required this.totalCalories,
    required this.totalProteinG,
    required this.totalCarbsG,
    required this.totalFatG,
    required this.waterMl,
    required this.completedSessions,
    required this.weightKg,
    required this.unitSystem,
    required this.onAddWater,
    required this.onQuickAddMeal,
    required this.onQuickUpdateWeight,
    required this.onNavigateTab,
  });

  final DemoStrings strings;
  final String athleteName;
  final String activePlanName;
  final int planCount;
  final int totalCalories;
  final double totalProteinG;
  final double totalCarbsG;
  final double totalFatG;
  final int waterMl;
  final int completedSessions;
  final double weightKg;
  final String unitSystem;
  final VoidCallback onAddWater;
  final ValueChanged<_DemoMeal> onQuickAddMeal;
  final ValueChanged<double> onQuickUpdateWeight;
  final ValueChanged<int> onNavigateTab;

  Future<void> _openQuickMealDialog(BuildContext context) async {
    final added = await showDialog<_DemoMeal>(
      context: context,
      builder: (_) => _DemoMealDialog(arabic: strings.arabic),
    );
    if (added != null) onQuickAddMeal(added);
  }

  Future<void> _openQuickWeightDialog(BuildContext context) async {
    final updated = await showDialog<double>(
      context: context,
      builder: (_) => _DemoWeightDialog(
        arabic: strings.arabic,
        weightKg: weightKg,
        unitSystem: unitSystem,
      ),
    );
    if (updated != null) onQuickUpdateWeight(updated);
  }

  @override
  Widget build(BuildContext context) {
    final ar = strings.arabic;
    final adherencePct = ((completedSessions / 14).clamp(0.0, 1.0) * 100)
        .round();
    return _DemoColumn(
      eyebrow: ar ? 'ابنِ أفضل نسخة منك' : 'BUILD YOUR BEST',
      title: ar ? 'مستعد يا $athleteName؟' : 'Ready, $athleteName?',
      subtitle: ar
          ? 'تقدر تفتح كل قائمة وتضيف وتعدّل البيانات مباشرة.'
          : 'Every section is interactive — add plans, meals, and metrics.',
      cards: [
        FitForgeAnimatedEntrance(
          child: FitForgeCommandWorkoutCard(
            planLabel: ar ? 'خطة التدريب' : 'Training plan',
            planBadge: ar ? '$planCount خطط' : '$planCount plans',
            planTitle: activePlanName,
            durationLabel: ar ? '55 د • 6 تمارين' : '55m • 6 exercises',
            weightLabel: UnitConverter.formatWeight(
              weightKg,
              unitSystem,
              arabic: ar,
            ),
            startButtonLabel: ar ? 'ابدأ التمرين' : 'Start training',
            exercises: ar
                ? const [
                    FitForgeExerciseMini(name: 'صدر مستوي', scheme: '4×8'),
                    FitForgeExerciseMini(name: 'أكتاف دمبل', scheme: '3×10'),
                    FitForgeExerciseMini(name: 'ترايسبس حبل', scheme: '3×12'),
                  ]
                : const [
                    FitForgeExerciseMini(name: 'Bench Press', scheme: '4×8'),
                    FitForgeExerciseMini(name: 'DB Shoulder', scheme: '3×10'),
                    FitForgeExerciseMini(name: 'Rope Pushdown', scheme: '3×12'),
                  ],
            onStartWorkout: () => onNavigateTab(1),
            onTapCard: () => onNavigateTab(1),
          ),
        ),
        const SizedBox(height: 12),
        FitForgeAnimatedEntrance(
          delayMs: 50,
          child: FitForgeQuickLogChipRow(
            actions: [
              FitForgeQuickChipAction(
                icon: Icons.restaurant_rounded,
                label: ar ? '+ وجبة سريعة' : '+ Quick meal',
                accent: FitForgeColors.coral,
                onTap: () => _openQuickMealDialog(context),
              ),
              FitForgeQuickChipAction(
                icon: Icons.water_drop_rounded,
                label: '+250 ml',
                accent: FitForgeColors.mint,
                onTap: onAddWater,
              ),
              FitForgeQuickChipAction(
                icon: Icons.monitor_weight_outlined,
                label: ar ? 'تحديث الوزن' : 'Update weight',
                accent: FitForgeColors.lime,
                onTap: () => _openQuickWeightDialog(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        FitForgeAnimatedEntrance(
          delayMs: 95,
          child: FitForgeNutritionHydrationBento(
            nutritionTitle: ar ? 'التغذية' : 'Nutrition',
            caloriesText: '$totalCalories',
            caloriesTargetText: ar ? '/ 2400 سعرة' : '/ 2,400 kcal',
            calorieProgress: totalCalories / 2400,
            macroSummary:
                'P ${totalProteinG.toStringAsFixed(0)}g • C ${totalCarbsG.toStringAsFixed(0)}g • F ${totalFatG.toStringAsFixed(0)}g',
            hydrationTitle: ar ? 'الترطيب' : 'Hydration',
            waterText: '$waterMl ml',
            waterTargetText: '/ 2500 ml',
            waterProgress: waterMl / 2500,
            quickWaterLabel: '+250 ml',
            onTapNutrition: () => onNavigateTab(2),
            onTapHydration: () => onNavigateTab(2),
            onAddWater: onAddWater,
          ),
        ),
        const SizedBox(height: 12),
        FitForgeAnimatedEntrance(
          delayMs: 140,
          child: FitForgeConsistencyHeatmapCard(
            title: ar ? 'التقدم' : 'Progress',
            sessionsBadge: ar
                ? '$completedSessions جلسة مكتملة'
                : '$completedSessions sessions completed',
            windowLabel: ar ? 'آخر 14 يوم' : 'Last 14 days',
            adherenceLabel: ar
                ? 'معدل الالتزام $adherencePct%'
                : '$adherencePct% consistency',
            activeDays: const [0, 2, 3, 2, 0, 2, 3, 1, 3, 3, 2, 2, 3, 3],
            onTap: () => onNavigateTab(3),
          ),
        ),
      ],
    );
  }
}

class _DemoWorkouts extends StatefulWidget {
  const _DemoWorkouts({
    required this.strings,
    required this.plans,
    required this.exercises,
    required this.unitSystem,
    required this.onAddPlan,
    required this.onAddExercise,
    required this.onCompleteSession,
    required this.onStateChanged,
  });

  final DemoStrings strings;
  final List<_DemoPlan> plans;
  final List<_DemoExercise> exercises;
  final String unitSystem;
  final ValueChanged<_DemoPlan> onAddPlan;
  final ValueChanged<_DemoExercise> onAddExercise;
  final VoidCallback onCompleteSession;
  final VoidCallback onStateChanged;

  @override
  State<_DemoWorkouts> createState() => _DemoWorkoutsState();
}

class _DemoWorkoutsState extends State<_DemoWorkouts> {
  static const _baseline = ExerciseHistorySnapshot(
    lastSets: [
      PreviousSetPerformance(setNumber: 1, weightKg: 80, reps: 10, rir: 2.5),
      PreviousSetPerformance(setNumber: 2, weightKg: 80, reps: 9, rir: 2),
    ],
    bestWeightKg: 80,
    bestEstimated1RmKg: 106.7,
  );

  Timer? _timer;
  int _restSeconds = 0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startRest(int seconds) {
    _timer?.cancel();
    setState(() => _restSeconds = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_restSeconds <= 1) {
        t.cancel();
        setState(() => _restSeconds = 0);
      } else {
        setState(() => _restSeconds--);
      }
    });
  }

  Future<void> _openAddPlanDialog() async {
    final ar = widget.strings.arabic;
    final created = await showDialog<_DemoPlan>(
      context: context,
      builder: (_) => _DemoPlanDialog(arabic: ar),
    );
    if (created != null) widget.onAddPlan(created);
  }

  Future<void> _openAddExerciseDialog() async {
    final ar = widget.strings.arabic;
    final created = await showDialog<_DemoExercise>(
      context: context,
      builder: (_) => _DemoExerciseDialog(arabic: ar),
    );
    if (created != null) widget.onAddExercise(created);
  }

  Future<void> _openPlanSheet(_DemoPlan plan) async {
    final ar = widget.strings.arabic;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(plan.name),
          content: Text(
            '${plan.daysPerWeek} ${ar ? 'أيام أسبوعيًا' : 'days/week'}\n${plan.focus}',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ar ? 'إغلاق' : 'Close'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openPlateCalc(double weightKg) async {
    final ar = widget.strings.arabic;
    final breakdown = BarbellPlateCalculator.calculate(targetKg: weightKg);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(ar ? 'حاسبة ألواح البار' : 'Barbell plate calculator'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ar
                    ? 'الوزن المستهدف: ${weightKg.toStringAsFixed(1)} كغ (بار 20 كغ)'
                    : 'Target: ${weightKg.toStringAsFixed(1)} kg (20 kg bar)',
              ),
              const SizedBox(height: 12),
              Text(
                ar ? 'الألواح في كل جانب:' : 'Plates per side:',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: breakdown.platesPerSide
                    .map(
                      (p) => Chip(
                        label: Text(
                          '${p % 1 == 0 ? p.toStringAsFixed(0) : p} kg',
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(ar ? 'تم' : 'Done'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.strings.arabic;
    final suggested = _baseline.suggestedWeightKg(targetRepsMax: 10);

    return _DemoColumn(
      eyebrow: ar ? 'التدريب' : 'TRAINING',
      title: ar ? 'خططك التدريبية' : 'Your training plans',
      subtitle: ar
          ? 'أضف خططًا وتمارين جديدة أو جرّب التسجيل المباشر.'
          : 'Add plans and exercises or try live set logging below.',
      cards: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.tonalIcon(
              onPressed: _openAddPlanDialog,
              icon: const Icon(Icons.add),
              label: Text(ar ? 'خطة جديدة' : 'New plan'),
            ),
            OutlinedButton.icon(
              onPressed: _openAddExerciseDialog,
              icon: const Icon(Icons.fitness_center_rounded),
              label: Text(ar ? 'إضافة تمرين للجلسة' : 'Add exercise'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...widget.plans.map(
          (plan) => _DemoCard(
            icon: Icons.bolt_rounded,
            title: plan.name,
            value:
                '${plan.daysPerWeek} ${ar ? 'أيام أسبوعيًا' : 'days/week'} • ${plan.focus}',
            onTap: () => _openPlanSheet(plan),
          ),
        ),
        ...widget.exercises.asMap().entries.map((entry) {
          final ex = entry.value;
          final isFirst = entry.key == 0;
          final isPr = isFirst
              ? WorkoutPrDetector.isLivePr(
                  baseline: _baseline,
                  weightKg: ex.weightKg,
                  reps: ex.reps,
                )
              : false;
          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex.name,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800),
                            ),
                            Text(
                              ar ? 'الهدف: 8–10 تكرارات' : 'Target: 8–10 reps',
                              style: const TextStyle(
                                fontSize: 12,
                                color: FitForgeColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: ar ? 'حاسبة ألواح البار' : 'Plate calculator',
                        onPressed: () => _openPlateCalc(ex.weightKg),
                        icon: const Icon(Icons.calculate_outlined),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => _startRest(90),
                        icon: const Icon(Icons.timer_outlined, size: 16),
                        label: Text(
                          _restSeconds > 0 ? '${_restSeconds}s' : '90s',
                        ),
                      ),
                    ],
                  ),
                  if (isFirst) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: FitForgeColors.surfaceStrong,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: FitForgeColors.outline),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.push_pin_outlined,
                            size: 16,
                            color: FitForgeColors.mint,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ar
                                  ? 'ملاحظة مثبتة: ثبات 1 ثانية أسفل الصدر'
                                  : 'Pinned note: Pause 1s on chest',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (suggested != null)
                          Chip(
                            side: BorderSide(
                              color: FitForgeColors.lime.withValues(
                                alpha: 0.45,
                              ),
                            ),
                            label: Text(
                              ar
                                  ? 'الهدف المقترح: ${suggested.toStringAsFixed(1)} كغ'
                                  : 'Next target: ${suggested.toStringAsFixed(1)} kg',
                              style: const TextStyle(
                                color: FitForgeColors.lime,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              ex.weightKg = 80;
                              ex.reps = 10;
                            });
                            widget.onStateChanged();
                          },
                          icon: const Icon(Icons.history, size: 16),
                          label: Text(ar ? 'نسخ السابق' : 'Fill previous'),
                        ),
                      ],
                    ),
                  ],
                  const Divider(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${UnitConverter.formatWeight(ex.weightKg, widget.unitSystem, arabic: ar)} × ${ex.reps} ${ar ? 'تكرار' : 'reps'}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            if (isFirst)
                              Text(
                                ar ? 'السابق: 80 كغ × 10' : 'Last: 80 kg × 10',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: FitForgeColors.muted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (isPr)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: FitForgeColors.lime,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'PR',
                            style: TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.w900,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: ar ? 'إنهاء الجولة' : 'Complete set',
                        onPressed: () {
                          setState(() => ex.done = !ex.done);
                          if (ex.done) _startRest(90);
                        },
                        icon: Icon(
                          ex.done
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: ex.done
                              ? FitForgeColors.lime
                              : FitForgeColors.muted,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          setState(
                            () => ex.weightKg = (ex.weightKg - 2.5).clamp(
                              20,
                              400,
                            ),
                          );
                          widget.onStateChanged();
                        },
                        child: const Text('−2.5 kg'),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          setState(() => ex.weightKg += 2.5);
                          widget.onStateChanged();
                        },
                        child: const Text('+2.5 kg'),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          setState(() => ex.reps += 1);
                          widget.onStateChanged();
                        },
                        child: Text(ar ? '+1 تكرار' : '+1 rep'),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (v) => setState(() => ex.setType = v),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'working',
                            child: Text(ar ? 'عادي' : 'Normal'),
                          ),
                          PopupMenuItem(
                            value: 'warmup',
                            child: Text(ar ? 'إحماء (W)' : 'Warmup (W)'),
                          ),
                          PopupMenuItem(
                            value: 'drop',
                            child: Text(ar ? 'دروب سيت (D)' : 'Drop set (D)'),
                          ),
                          PopupMenuItem(
                            value: 'failure',
                            child: Text(ar ? 'فشل عضلي (F)' : 'Failure (F)'),
                          ),
                        ],
                        child: Chip(
                          label: Text(switch (ex.setType) {
                            'warmup' => ar ? 'إحماء (W)' : 'WARMUP',
                            'drop' => ar ? 'دروب سيت (D)' : 'DROP',
                            'failure' => ar ? 'فشل عضلي (F)' : 'FAILURE',
                            _ => ar ? 'جولة أساسية' : 'Working set',
                          }),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: widget.onCompleteSession,
          icon: const Icon(Icons.check_rounded),
          label: Text(ar ? 'حفظ وإنهاء الجلسة' : 'Complete & log session'),
        ),
      ],
    );
  }
}

class _DemoNutrition extends StatelessWidget {
  const _DemoNutrition({
    required this.strings,
    required this.meals,
    required this.copiedYesterday,
    required this.waterMl,
    required this.onCopyYesterday,
    required this.onAddMeal,
    required this.onRemoveMeal,
    required this.onAddWater,
  });

  final DemoStrings strings;
  final List<_DemoMeal> meals;
  final bool copiedYesterday;
  final int waterMl;
  final VoidCallback onCopyYesterday;
  final ValueChanged<_DemoMeal> onAddMeal;
  final ValueChanged<int> onRemoveMeal;
  final ValueChanged<int> onAddWater;

  Future<void> _openAddMealDialog(BuildContext context) async {
    final meal = await showDialog<_DemoMeal>(
      context: context,
      builder: (_) => _DemoMealDialog(arabic: strings.arabic),
    );
    if (meal != null) onAddMeal(meal);
  }

  @override
  Widget build(BuildContext context) {
    final ar = strings.arabic;
    const target = 2400;
    final consumed = meals.fold<int>(0, (s, m) => s + m.calories);
    final remaining = target - consumed;
    final protein = meals.fold<double>(0, (s, m) => s + m.protein);
    final carbs = meals.fold<double>(0, (s, m) => s + m.carbs);
    final fat = meals.fold<double>(0, (s, m) => s + m.fat);
    final totalEnergy = math.max(1.0, protein * 4 + carbs * 4 + fat * 9);

    return _DemoColumn(
      eyebrow: ar ? 'التغذية' : 'FUEL',
      title: ar ? 'غذِّ تدريبك' : 'Fuel your training',
      subtitle: ar
          ? 'أضف وجباتك أو انسخ وجبات أمس وتابع شرب الماء.'
          : 'Add meals, copy yesterday, and track hydration.',
      cards: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ar ? 'الملخص اليومي' : 'Daily summary',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text('$consumed / $target kcal'),
                        Text(
                          remaining >= 0
                              ? (ar
                                    ? '$remaining سعرة متبقية'
                                    : '$remaining kcal left')
                              : (ar
                                    ? '${remaining.abs()} سعرة زائدة'
                                    : '${remaining.abs()} kcal over'),
                          style: TextStyle(
                            color: remaining >= 0
                                ? FitForgeColors.mint
                                : FitForgeColors.coral,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'P ${((protein * 4 / totalEnergy) * 100).toStringAsFixed(0)}% • C ${((carbs * 4 / totalEnergy) * 100).toStringAsFixed(0)}% • F ${((fat * 9 / totalEnergy) * 100).toStringAsFixed(0)}%',
                  style: const TextStyle(
                    fontSize: 12,
                    color: FitForgeColors.muted,
                  ),
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(value: (consumed / target).clamp(0, 1)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () => _openAddMealDialog(context),
                      icon: const Icon(Icons.add),
                      label: Text(ar ? 'إضافة وجبة' : 'Add food'),
                    ),
                    OutlinedButton.icon(
                      onPressed: copiedYesterday ? null : onCopyYesterday,
                      icon: const Icon(Icons.copy_all_outlined, size: 18),
                      label: Text(
                        copiedYesterday
                            ? (ar
                                  ? 'تم نسخ وجبة الأمس (+420 سعرة)'
                                  : 'Copied yesterday’s meal (+420 kcal)')
                            : (ar ? 'نسخ وجبات أمس' : 'Copy yesterday'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ...meals.asMap().entries.map((entry) {
          final meal = entry.value;
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              title: Text(
                meal.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${meal.calories} kcal • P ${meal.protein.toStringAsFixed(0)}g • C ${meal.carbs.toStringAsFixed(0)}g • F ${meal.fat.toStringAsFixed(0)}g',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline),
                onPressed: () => onRemoveMeal(entry.key),
              ),
            ),
          );
        }),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ar ? 'تتبّع الماء' : 'Hydration',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text('$waterMl / 2500 ml'),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (waterMl / 2500).clamp(0, 1),
                  color: FitForgeColors.mint,
                  backgroundColor: FitForgeColors.surfaceStrong,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => onAddWater(250),
                      child: const Text('+250 ml'),
                    ),
                    OutlinedButton(
                      onPressed: () => onAddWater(500),
                      child: const Text('+500 ml'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DemoProgress extends StatelessWidget {
  const _DemoProgress({
    required this.strings,
    required this.completedSessions,
    required this.monthlyVolumeKg,
    required this.unitSystem,
    required this.onTapQuickTrain,
  });

  final DemoStrings strings;
  final int completedSessions;
  final double monthlyVolumeKg;
  final String unitSystem;
  final VoidCallback onTapQuickTrain;

  @override
  Widget build(BuildContext context) {
    final ar = strings.arabic;
    const days = [
      true,
      false,
      true,
      false,
      true,
      true,
      false,
      true,
      false,
      true,
      true,
      false,
      true,
      true,
    ];
    final muscles = [
      (label: ar ? 'الصدر (Chest)' : 'Chest', sets: 16, pct: 0.29),
      (label: ar ? 'الظهر (Back)' : 'Upper Back', sets: 14, pct: 0.25),
      (label: ar ? 'الأرجل (Legs)' : 'Legs', sets: 13, pct: 0.24),
      (label: ar ? 'الأكتاف (Shoulders)' : 'Shoulders', sets: 12, pct: 0.22),
    ];

    return _DemoColumn(
      eyebrow: ar ? 'الرؤى' : 'INSIGHTS',
      title: ar ? 'تقدمك' : 'Your progress',
      subtitle: ar
          ? '$completedSessions جلسة مكتملة • إجمالي ${monthlyVolumeKg.toStringAsFixed(0)} كغ'
          : '$completedSessions completed • ${monthlyVolumeKg.toStringAsFixed(0)} kg total volume',
      cards: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      ar ? 'الالتزام خلال 14 يومًا' : '14-day consistency',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Chip(
                      avatar: const Icon(
                        Icons.local_fire_department_rounded,
                        size: 16,
                        color: FitForgeColors.lime,
                      ),
                      label: Text(
                        ar ? 'سلسلة 6 أسابيع' : '6 weeks streak',
                        style: const TextStyle(
                          color: FitForgeColors.lime,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: days
                      .map(
                        (active) => Expanded(
                          child: Container(
                            height: 22,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: active
                                  ? FitForgeColors.lime
                                  : FitForgeColors.surfaceStrong,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: active
                                    ? FitForgeColors.lime
                                    : FitForgeColors.outline,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'توزيع العضلات (30 يوم)' : '30-day muscle distribution',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                ...muscles.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(m.label),
                            Text(
                              '${m.sets} sets • ${(m.pct * 100).toStringAsFixed(0)}%',
                              style: const TextStyle(
                                color: FitForgeColors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        LinearProgressIndicator(
                          value: m.pct,
                          color: FitForgeColors.mint,
                          backgroundColor: FitForgeColors.surfaceStrong,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _DemoCard(
          icon: Icons.emoji_events_rounded,
          title: 'Best lift',
          value:
              'Bench press • ${UnitConverter.formatWeight(82.5, unitSystem, arabic: ar)}',
          onTap: onTapQuickTrain,
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'تقويم التدريب الشهري' : 'Training calendar',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(30, (i) {
                    final day = i + 1;
                    final active = {
                      1,
                      3,
                      5,
                      8,
                      10,
                      12,
                      15,
                      17,
                      19,
                      22,
                      24,
                      26,
                      28,
                    }.contains(day);
                    return Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: active
                            ? FitForgeColors.lime
                            : FitForgeColors.surfaceStrong,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$day',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: active ? Colors.black : FitForgeColors.muted,
                        ),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DemoProfile extends StatelessWidget {
  const _DemoProfile({
    required this.strings,
    required this.athleteName,
    required this.heightCm,
    required this.weightKg,
    required this.goal,
    required this.unitSystem,
    required this.onUpdateWeight,
    required this.onUpdateProfile,
  });

  final DemoStrings strings;
  final String athleteName;
  final double heightCm;
  final double weightKg;
  final String goal;
  final String unitSystem;
  final ValueChanged<double> onUpdateWeight;
  final void Function({
    required String name,
    required double heightCm,
    required String goal,
    required String unitSystem,
  })
  onUpdateProfile;

  Future<void> _openWeightDialog(BuildContext context) async {
    final updated = await showDialog<double>(
      context: context,
      builder: (_) => _DemoWeightDialog(
        arabic: strings.arabic,
        weightKg: weightKg,
        unitSystem: unitSystem,
      ),
    );
    if (updated != null) onUpdateWeight(updated);
  }

  Future<void> _openEditProfileDialog(BuildContext context) async {
    final updated =
        await showDialog<
          ({String name, double heightCm, String goal, String unitSystem})
        >(
          context: context,
          builder: (_) => _DemoEditProfileDialog(
            arabic: strings.arabic,
            athleteName: athleteName,
            heightCm: heightCm,
            goal: goal,
            unitSystem: unitSystem,
          ),
        );
    if (updated != null) {
      onUpdateProfile(
        name: updated.name,
        heightCm: updated.heightCm,
        goal: updated.goal,
        unitSystem: updated.unitSystem,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = strings.arabic;
    final goalLabel = switch (goal) {
      'fat_loss' => ar ? 'خسارة الدهون' : 'Lose fat',
      'performance' => ar ? 'تحسين الأداء' : 'Performance',
      _ => ar ? 'بناء العضلات' : 'Build muscle',
    };
    return _DemoColumn(
      eyebrow: ar ? 'ملف الرياضي' : 'ATHLETE PROFILE',
      title: athleteName,
      subtitle:
          '$goalLabel • ${unitSystem == 'imperial' ? (ar ? 'إمبريالي (lb)' : 'Imperial (lb)') : (ar ? 'متري (kg)' : 'Metric (kg)')}',
      cards: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => _openEditProfileDialog(context),
              icon: const Icon(Icons.edit_outlined),
              label: Text(ar ? 'تعديل الملف والهدف' : 'Edit profile'),
            ),
            OutlinedButton.icon(
              onPressed: () => _openWeightDialog(context),
              icon: const Icon(Icons.monitor_weight_outlined),
              label: Text(ar ? 'إضافة قياس وزن' : 'Add weight'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _DemoCard(
          icon: Icons.height_rounded,
          title: 'Height',
          value: '${heightCm.toStringAsFixed(0)} cm',
          onTap: () => _openEditProfileDialog(context),
        ),
        _DemoCard(
          icon: Icons.monitor_weight_outlined,
          title: 'Latest weight',
          value: UnitConverter.formatWeight(weightKg, unitSystem, arabic: ar),
          onTap: () => _openWeightDialog(context),
        ),
        _DemoCard(
          icon: Icons.flag_rounded,
          title: 'Goal',
          value: goalLabel,
          onTap: () => _openEditProfileDialog(context),
        ),
      ],
    );
  }
}

class _DemoColumn extends StatelessWidget {
  const _DemoColumn({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.cards,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ListView(
      padding: const EdgeInsets.only(bottom: 92),
      shrinkWrap: true,
      children: [
        Text(
          eyebrow,
          style: TextStyle(
            color: FitForgeColors.lime,
            fontWeight: FontWeight.w800,
            letterSpacing: rtl ? 0 : 1.4,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: Theme.of(
            context,
          ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 6),
        Text(subtitle, style: const TextStyle(color: FitForgeColors.muted)),
        const SizedBox(height: 24),
        ...cards,
      ],
    );
  }
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({
    required this.icon,
    required this.title,
    required this.value,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final visibleTitle = rtl ? _arabicTitle(title) : title;
    return Semantics(
      container: true,
      label: '$visibleTitle. $value',
      child: Card(
        margin: const EdgeInsets.only(bottom: 12),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 10,
          ),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFF1A2825),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: FitForgeColors.mint),
          ),
          title: Text(
            visibleTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            value,
            style: const TextStyle(color: FitForgeColors.muted),
          ),
          trailing: const ExcludeSemantics(
            child: Icon(Icons.arrow_forward_rounded),
          ),
        ),
      ),
    );
  }
}

String _arabicTitle(String value) =>
    const {
      'Training plan': 'خطة التدريب',
      'Nutrition': 'التغذية',
      'Progress': 'التقدم',
      'Forge Strong': 'برنامج القوة',
      'Next session': 'الجلسة القادمة',
      'Daily summary': 'الملخص اليومي',
      'Today’s food': 'طعام اليوم',
      'Sessions': 'الجلسات',
      'Volume': 'الحجم التدريبي',
      'Best lift': 'أفضل رفعة',
      'Height': 'الطول',
      'Latest weight': 'آخر وزن',
      'Goal': 'الهدف',
    }[value] ??
    value;

class _DemoPlanDialog extends StatefulWidget {
  const _DemoPlanDialog({required this.arabic});
  final bool arabic;

  @override
  State<_DemoPlanDialog> createState() => _DemoPlanDialogState();
}

class _DemoPlanDialogState extends State<_DemoPlanDialog> {
  final _nameCtrl = TextEditingController();
  int _days = 4;

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.arabic;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        title: Text(ar ? 'خطة تدريبية جديدة' : 'New training plan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: ar ? 'اسم الخطة' : 'Plan name',
                  hintText: ar ? 'مثال: علوي / سفلي' : 'e.g. Upper / Lower',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: _days,
                decoration: InputDecoration(
                  labelText: ar ? 'أيام الأسبوع' : 'Days per week',
                ),
                items: [3, 4, 5, 6]
                    .map((d) => DropdownMenuItem(value: d, child: Text('$d')))
                    .toList(),
                onChanged: (v) => setState(() => _days = v ?? 4),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final clean = _nameCtrl.text.trim();
              if (clean.isEmpty) return;
              Navigator.pop(
                context,
                _DemoPlan(
                  name: clean,
                  daysPerWeek: _days,
                  focus: ar ? 'خطة مخصصة' : 'Custom split',
                ),
              );
            },
            child: Text(ar ? 'إضافة' : 'Add'),
          ),
        ],
      ),
    );
  }
}

class _DemoExerciseDialog extends StatefulWidget {
  const _DemoExerciseDialog({required this.arabic});
  final bool arabic;

  @override
  State<_DemoExerciseDialog> createState() => _DemoExerciseDialogState();
}

class _DemoExerciseDialogState extends State<_DemoExerciseDialog> {
  final _nameCtrl = TextEditingController();
  final _weightCtrl = TextEditingController(text: '40');
  final _repsCtrl = TextEditingController(text: '10');

  @override
  void dispose() {
    _nameCtrl.dispose();
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.arabic;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        title: Text(ar ? 'إضافة تمرين للجلسة' : 'Add exercise to session'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: ar ? 'اسم التمرين' : 'Exercise name',
                  hintText: ar ? 'مثال: سحب أرضي' : 'e.g. Lat Pulldown',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _weightCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: ar ? 'الوزن (كغ)' : 'Weight (kg)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _repsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: ar ? 'التكرارات' : 'Reps',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final clean = _nameCtrl.text.trim();
              if (clean.isEmpty) return;
              Navigator.pop(
                context,
                _DemoExercise(
                  name: clean,
                  weightKg: double.tryParse(_weightCtrl.text.trim()) ?? 40,
                  reps: int.tryParse(_repsCtrl.text.trim()) ?? 10,
                ),
              );
            },
            child: Text(ar ? 'إضافة' : 'Add'),
          ),
        ],
      ),
    );
  }
}

class _DemoMealDialog extends StatefulWidget {
  const _DemoMealDialog({required this.arabic});
  final bool arabic;

  @override
  State<_DemoMealDialog> createState() => _DemoMealDialogState();
}

class _DemoMealDialogState extends State<_DemoMealDialog> {
  final _nameCtrl = TextEditingController();
  final _calCtrl = TextEditingController(text: '450');
  final _proCtrl = TextEditingController(text: '35');
  final _carbCtrl = TextEditingController(text: '45');
  final _fatCtrl = TextEditingController(text: '12');

  @override
  void dispose() {
    for (final c in [_nameCtrl, _calCtrl, _proCtrl, _carbCtrl, _fatCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.arabic;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        title: Text(ar ? 'إضافة وجبة جديدة' : 'Add food entry'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: ar ? 'اسم الوجبة' : 'Food name',
                  hintText: ar ? 'مثال: كبسة دجاج' : 'e.g. Grilled Salmon',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _calCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: ar ? 'السعرات' : 'Calories',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _proCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: ar ? 'بروتين' : 'P (g)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _carbCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: ar ? 'كارب' : 'C (g)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _fatCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: ar ? 'دهون' : 'F (g)',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final clean = _nameCtrl.text.trim();
              if (clean.isEmpty) return;
              Navigator.pop(
                context,
                _DemoMeal(
                  name: clean,
                  calories: int.tryParse(_calCtrl.text.trim()) ?? 400,
                  protein: double.tryParse(_proCtrl.text.trim()) ?? 30,
                  carbs: double.tryParse(_carbCtrl.text.trim()) ?? 40,
                  fat: double.tryParse(_fatCtrl.text.trim()) ?? 10,
                ),
              );
            },
            child: Text(ar ? 'إضافة' : 'Add'),
          ),
        ],
      ),
    );
  }
}

class _DemoWeightDialog extends StatefulWidget {
  const _DemoWeightDialog({
    required this.arabic,
    required this.weightKg,
    required this.unitSystem,
  });

  final bool arabic;
  final double weightKg;
  final String unitSystem;

  @override
  State<_DemoWeightDialog> createState() => _DemoWeightDialogState();
}

class _DemoWeightDialogState extends State<_DemoWeightDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(
      text: UnitConverter.kgToDisplay(
        widget.weightKg,
        widget.unitSystem,
      ).toStringAsFixed(1),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.arabic;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        title: Text(ar ? 'تسجيل قياس وزن جديد' : 'Log body weight'),
        content: TextField(
          controller: _ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText:
                '${ar ? 'الوزن' : 'Weight'} (${UnitConverter.weightUnit(widget.unitSystem, arabic: ar)})',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(_ctrl.text.trim());
              if (v == null || v <= 0) return;
              Navigator.pop(
                context,
                UnitConverter.displayToKg(v, widget.unitSystem),
              );
            },
            child: Text(ar ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
  }
}

class _DemoEditProfileDialog extends StatefulWidget {
  const _DemoEditProfileDialog({
    required this.arabic,
    required this.athleteName,
    required this.heightCm,
    required this.goal,
    required this.unitSystem,
  });

  final bool arabic;
  final String athleteName;
  final double heightCm;
  final String goal;
  final String unitSystem;

  @override
  State<_DemoEditProfileDialog> createState() => _DemoEditProfileDialogState();
}

class _DemoEditProfileDialogState extends State<_DemoEditProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _heightCtrl;
  late String _selectedGoal;
  late String _selectedUnits;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.athleteName);
    _heightCtrl = TextEditingController(
      text: widget.heightCm.toStringAsFixed(0),
    );
    _selectedGoal = widget.goal;
    _selectedUnits = widget.unitSystem;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _heightCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.arabic;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        title: Text(ar ? 'تعديل الملف الشخصي' : 'Edit profile'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(labelText: ar ? 'الاسم' : 'Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _heightCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: ar ? 'الطول (سم)' : 'Height (cm)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedGoal,
                decoration: InputDecoration(labelText: ar ? 'الهدف' : 'Goal'),
                items: [
                  DropdownMenuItem(
                    value: 'muscle_gain',
                    child: Text(ar ? 'بناء العضلات' : 'Build muscle'),
                  ),
                  DropdownMenuItem(
                    value: 'fat_loss',
                    child: Text(ar ? 'خسارة الدهون' : 'Lose fat'),
                  ),
                  DropdownMenuItem(
                    value: 'performance',
                    child: Text(ar ? 'الأداء الرياضي' : 'Performance'),
                  ),
                ],
                onChanged: (v) =>
                    setState(() => _selectedGoal = v ?? _selectedGoal),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedUnits,
                decoration: InputDecoration(
                  labelText: ar ? 'نظام الوحدات' : 'Units',
                ),
                items: [
                  DropdownMenuItem(
                    value: 'metric',
                    child: Text(ar ? 'متري (kg / cm)' : 'Metric (kg / cm)'),
                  ),
                  DropdownMenuItem(
                    value: 'imperial',
                    child: Text(
                      ar ? 'إمبريالي (lb / in)' : 'Imperial (lb / in)',
                    ),
                  ),
                ],
                onChanged: (v) =>
                    setState(() => _selectedUnits = v ?? _selectedUnits),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(ar ? 'إلغاء' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final clean = _nameCtrl.text.trim();
              if (clean.isEmpty) return;
              Navigator.pop(context, (
                name: clean,
                heightCm:
                    double.tryParse(_heightCtrl.text.trim()) ?? widget.heightCm,
                goal: _selectedGoal,
                unitSystem: _selectedUnits,
              ));
            },
            child: Text(ar ? 'حفظ' : 'Save'),
          ),
        ],
      ),
    );
  }
}
