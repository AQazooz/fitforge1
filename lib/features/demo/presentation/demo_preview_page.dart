import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../workouts/data/workout_repository.dart';

class DemoPreviewPage extends StatefulWidget {
  const DemoPreviewPage({super.key, this.arabic, this.onToggleLanguage});

  final bool? arabic;
  final VoidCallback? onToggleLanguage;

  @override
  State<DemoPreviewPage> createState() => _DemoPreviewPageState();
}

class _DemoPreviewPageState extends State<DemoPreviewPage> {
  int _selectedIndex = 0;
  bool _localArabic = true;

  bool get _arabic => widget.arabic ?? _localArabic;

  DemoStrings get _strings => DemoStrings(_arabic);

  void _toggleLanguage() {
    if (widget.onToggleLanguage != null) {
      widget.onToggleLanguage!();
    } else {
      setState(() => _localArabic = !_localArabic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compactAppBar = screenWidth < 460;
    final router = GoRouter.maybeOf(context);

    return Directionality(
      textDirection: _arabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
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
                  child: _page,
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
            ? NavigationBar(
                selectedIndex: _selectedIndex,
                onDestinationSelected: _select,
                destinations: _destinations,
              )
            : null,
      ),
    );
  }

  List<NavigationDestination> get _destinations => [
    NavigationDestination(
      icon: const Icon(Icons.grid_view_rounded),
      label: _strings.home,
    ),
    NavigationDestination(
      icon: const Icon(Icons.fitness_center_rounded),
      label: _strings.train,
    ),
    NavigationDestination(
      icon: const Icon(Icons.restaurant_rounded),
      label: _strings.nutrition,
    ),
    NavigationDestination(
      icon: const Icon(Icons.insights_rounded),
      label: _strings.progress,
    ),
    NavigationDestination(
      icon: const Icon(Icons.person_rounded),
      label: _strings.profileNav,
    ),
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
    0 => _DemoHome(strings: _strings, onNavigateTab: _select),
    1 => _DemoWorkouts(strings: _strings),
    2 => _DemoNutrition(strings: _strings),
    3 => _DemoProgress(strings: _strings),
    _ => _DemoProfile(strings: _strings),
  };

  void _select(int index) => setState(() => _selectedIndex = index);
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
  const _DemoHome({required this.strings, required this.onNavigateTab});
  final DemoStrings strings;
  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final ar = strings.arabic;
    return _DemoColumn(
      eyebrow: ar ? 'ابنِ أفضل نسخة منك' : 'BUILD YOUR BEST',
      title: ar ? 'مستعد للتمرين؟' : 'Ready to train?',
      subtitle: ar
          ? 'اختر أي قسم لتجربة التحديثات الجديدة تفاعليًا.'
          : 'Tap any section to try the upgraded FitForge tools.',
      cards: [
        _DemoCard(
          icon: Icons.fitness_center_rounded,
          title: 'Training plan',
          value: 'Push day • 4 exercises',
          onTap: () => onNavigateTab(1),
        ),
        _DemoCard(
          icon: Icons.restaurant_rounded,
          title: 'Nutrition',
          value: '1,840 / 2,400 kcal',
          onTap: () => onNavigateTab(2),
        ),
        _DemoCard(
          icon: Icons.insights_rounded,
          title: 'Progress',
          value: '12 sessions this month',
          onTap: () => onNavigateTab(3),
        ),
        Card(
          color: FitForgeColors.surfaceStrong,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ar ? 'أبرز التحديثات الجديدة' : 'New features included',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: FitForgeColors.lime,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(
                      label: Text(
                        ar ? 'حاسبة ألواح البار' : 'Barbell plate calculator',
                      ),
                    ),
                    Chip(
                      label: Text(
                        ar ? 'اكتشاف الأرقام القياسية PR' : 'Live PR detection',
                      ),
                    ),
                    Chip(
                      label: Text(
                        ar ? 'توزيع العضلات 30 يوم' : '30-day muscle heatmap',
                      ),
                    ),
                    Chip(
                      label: Text(
                        ar ? 'نسخ وجبات أمس' : 'Copy yesterday meals',
                      ),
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

class _DemoWorkouts extends StatefulWidget {
  const _DemoWorkouts({required this.strings});
  final DemoStrings strings;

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

  double _weightKg = 82.5;
  int _reps = 10;
  String _setType = 'working';
  bool _setDone = false;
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

  void _fillPrevious() {
    final prev = _baseline.lastSets.first;
    setState(() {
      _weightKg = prev.weightKg ?? 80;
      _reps = prev.reps ?? 10;
    });
  }

  Future<void> _openPlateCalc() async {
    final ar = widget.strings.arabic;
    final breakdown = BarbellPlateCalculator.calculate(targetKg: _weightKg);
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
                    ? 'الوزن المستهدف: ${_weightKg.toStringAsFixed(1)} كغ (بار 20 كغ)'
                    : 'Target: ${_weightKg.toStringAsFixed(1)} kg (20 kg bar)',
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
    final isPr = WorkoutPrDetector.isLivePr(
      baseline: _baseline,
      weightKg: _weightKg,
      reps: _reps,
    );

    return _DemoColumn(
      eyebrow: ar ? 'التدريب' : 'TRAINING',
      title: ar ? 'خططك التدريبية' : 'Your training plans',
      subtitle: ar
          ? 'جرّب تسجيل الجولة، اقتراح الوزن، وحاسبة الألواح مباشرة.'
          : 'Try live set logging, overload targets, and plate math below.',
      cards: [
        const _DemoCard(
          icon: Icons.bolt_rounded,
          title: 'Forge Strong',
          value: '4 days/week • Today: Push day',
        ),
        Card(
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
                            ar
                                ? 'ضغط صدر بالبار (Barbell Bench)'
                                : 'Barbell Bench Press',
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
                      onPressed: _openPlateCalc,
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
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: FitForgeColors.surfaceStrong,
                    borderRadius: BorderRadius.circular(10),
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
                          color: FitForgeColors.lime.withValues(alpha: 0.45),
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
                      onPressed: _fillPrevious,
                      icon: const Icon(Icons.history, size: 16),
                      label: Text(ar ? 'نسخ السابق' : 'Fill previous'),
                    ),
                  ],
                ),
                const Divider(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ar
                                ? '${_weightKg.toStringAsFixed(1)} كغ × $_reps تكرار'
                                : '${_weightKg.toStringAsFixed(1)} kg × $_reps reps',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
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
                        setState(() => _setDone = !_setDone);
                        if (_setDone) _startRest(90);
                      },
                      icon: Icon(
                        _setDone
                            ? Icons.check_circle
                            : Icons.radio_button_unchecked,
                        color: _setDone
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
                      onPressed: () => setState(
                        () => _weightKg = (_weightKg - 2.5).clamp(20, 400),
                      ),
                      child: const Text('−2.5 kg'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _weightKg += 2.5),
                      child: const Text('+2.5 kg'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _reps += 1),
                      child: Text(ar ? '+1 تكرار' : '+1 rep'),
                    ),
                    PopupMenuButton<String>(
                      onSelected: (v) => setState(() => _setType = v),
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
                        label: Text(switch (_setType) {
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
        ),
      ],
    );
  }
}

class _DemoNutrition extends StatefulWidget {
  const _DemoNutrition({required this.strings});
  final DemoStrings strings;

  @override
  State<_DemoNutrition> createState() => _DemoNutritionState();
}

class _DemoNutritionState extends State<_DemoNutrition> {
  bool _copiedYesterday = false;
  int _waterMl = 1500;

  @override
  Widget build(BuildContext context) {
    final ar = widget.strings.arabic;
    final consumed = _copiedYesterday ? 2260 : 1840;
    const target = 2400;
    final remaining = target - consumed;
    final protein = _copiedYesterday ? 162.0 : 128.0;
    final carbs = _copiedYesterday ? 245.0 : 210.0;
    final fat = _copiedYesterday ? 68.0 : 54.0;
    final totalEnergy = protein * 4 + carbs * 4 + fat * 9;

    return _DemoColumn(
      eyebrow: ar ? 'التغذية' : 'FUEL',
      title: ar ? 'غذِّ تدريبك' : 'Fuel your training',
      subtitle: ar
          ? 'نسخ وجبات أمس وحساب السعرات المتبقية وتوزيع الطاقة.'
          : '1-tap Copy yesterday meals, remaining budget, and macro split.',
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
                          ar
                              ? '$remaining سعرة متبقية'
                              : '$remaining kcal left',
                          style: const TextStyle(
                            color: FitForgeColors.mint,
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
                FilledButton.tonalIcon(
                  onPressed: _copiedYesterday
                      ? null
                      : () => setState(() => _copiedYesterday = true),
                  icon: const Icon(Icons.copy_all_outlined, size: 18),
                  label: Text(
                    _copiedYesterday
                        ? (ar
                              ? 'تم نسخ وجبة الأمس (+420 سعرة)'
                              : 'Copied yesterday’s meal (+420 kcal)')
                        : (ar ? 'نسخ وجبات أمس' : 'Copy yesterday'),
                  ),
                ),
              ],
            ),
          ),
        ),
        _DemoCard(
          icon: Icons.restaurant_menu_rounded,
          title: 'Today’s food',
          value: _copiedYesterday
              ? (ar
                    ? 'زبادي يوناني • طبق دجاج • شوفان • مخفوق بروتين'
                    : 'Greek yogurt • Chicken bowl • Oats • Whey shake')
              : 'Greek yogurt • Chicken bowl • Oats',
        ),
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
                    Text('$_waterMl / 2500 ml'),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: (_waterMl / 2500).clamp(0, 1),
                  color: FitForgeColors.mint,
                  backgroundColor: FitForgeColors.surfaceStrong,
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: () => setState(() => _waterMl += 250),
                      child: const Text('+250 ml'),
                    ),
                    OutlinedButton(
                      onPressed: () => setState(() => _waterMl += 500),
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
  const _DemoProgress({required this.strings});
  final DemoStrings strings;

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
          ? 'خريطة الالتزام وتوزيع العضلات لآخر 30 يومًا.'
          : '14-day consistency heatmap and 30-day muscle balance.',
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
        const _DemoCard(
          icon: Icons.emoji_events_rounded,
          title: 'Best lift',
          value: 'Bench press • 82.5 kg',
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
  const _DemoProfile({required this.strings});
  final DemoStrings strings;
  @override
  Widget build(BuildContext context) => _DemoColumn(
    eyebrow: strings.arabic ? 'ملف الرياضي' : 'ATHLETE PROFILE',
    title: strings.arabic ? 'أليكس مورغان' : 'Alex Morgan',
    subtitle: strings.arabic
        ? 'بناء العضلات • متوسط • الوحدات المترية'
        : 'Build muscle • Intermediate • Metric units',
    cards: const [
      _DemoCard(icon: Icons.height_rounded, title: 'Height', value: '178 cm'),
      _DemoCard(
        icon: Icons.monitor_weight_outlined,
        title: 'Latest weight',
        value: '76.4 kg',
      ),
      _DemoCard(
        icon: Icons.flag_rounded,
        title: 'Goal',
        value: 'Build your strongest self',
      ),
    ],
  );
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
    final visibleValue = rtl ? _arabicValue(value) : value;
    return Semantics(
      container: true,
      label: '$visibleTitle. $visibleValue',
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
              color: const Color(0xFF243119),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: FitForgeColors.lime),
          ),
          title: Text(
            visibleTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          subtitle: Text(
            visibleValue,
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

String _arabicValue(String value) =>
    const {
      'Push day • 4 exercises': 'يوم الدفع • ٤ تمارين',
      '1,840 / 2,400 kcal': '١٬٨٤٠ / ٢٬٤٠٠ سعرة',
      '12 sessions this month': '١٢ جلسة هذا الشهر',
      '4 days/week • Today: Push day': '٤ أيام أسبوعيًا • اليوم: يوم الدفع',
      'Bench press • Rows • Shoulder press': 'ضغط صدر • سحب • ضغط كتف',
      '1,840 / 2,400 kcal • 128g protein': '١٬٨٤٠ / ٢٬٤٠٠ سعرة • ١٢٨غ بروتين',
      'Greek yogurt • Chicken bowl • Oats': 'زبادي يوناني • طبق دجاج • شوفان',
      '12 completed': '١٢ مكتملة',
      '18,420 kg • +14% this month': '١٨٬٤٢٠ كغ • زيادة ١٤٪ هذا الشهر',
      'Bench press • 82.5 kg': 'ضغط صدر • ٨٢٫٥ كغ',
      '178 cm': '١٧٨ سم',
      '76.4 kg': '٧٦٫٤ كغ',
      'Build your strongest self': 'ابنِ أقوى نسخة منك',
    }[value] ??
    value;
