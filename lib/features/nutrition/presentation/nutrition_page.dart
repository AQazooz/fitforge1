import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../app/responsive.dart';
import '../../../core/config/supabase_config.dart';
import '../data/nutrition_repository.dart';

final nutritionRepositoryProvider = Provider<NutritionRepository?>((ref) {
  final client = SupabaseConfig.client;
  return client == null ? null : NutritionRepository(client);
});

final nutritionDayProvider = FutureProvider.family<NutritionDay, DateTime>((
  ref,
  day,
) async {
  final repo = ref.watch(nutritionRepositoryProvider);
  if (repo == null) throw StateError('Supabase is not configured.');
  return repo.loadDay(day);
});

class NutritionPage extends ConsumerStatefulWidget {
  const NutritionPage({super.key});

  @override
  ConsumerState<NutritionPage> createState() => _NutritionPageState();
}

class _NutritionPageState extends ConsumerState<NutritionPage> {
  late DateTime _selectedDay;
  bool _copyingYesterday = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  void _refresh() => ref.invalidate(nutritionDayProvider(_selectedDay));

  void _changeDay(int offset) {
    setState(() {
      _selectedDay = _selectedDay.add(Duration(days: offset));
    });
  }

  Future<void> _addOrEditFood({Map<String, dynamic>? existing}) async {
    final repo = ref.read(nutritionRepositoryProvider);
    if (repo == null) return;
    final result = await showDialog<_FoodFormResult>(
      context: context,
      builder: (_) => _FoodDialog(existing: existing),
    );
    if (result == null) return;
    try {
      if (existing == null) {
        await repo.addFood(
          consumedAt: DateTime(
            _selectedDay.year,
            _selectedDay.month,
            _selectedDay.day,
            result.time.hour,
            result.time.minute,
          ),
          foodName: result.foodName,
          mealType: result.mealType,
          calories: result.calories,
          proteinG: result.protein,
          carbsG: result.carbs,
          fatG: result.fat,
          servingSize: result.servingSize,
        );
      } else {
        await repo.updateFood(
          id: existing['id'] as String,
          foodName: result.foodName,
          mealType: result.mealType,
          calories: result.calories,
          proteinG: result.protein,
          carbsG: result.carbs,
          fatG: result.fat,
          servingSize: result.servingSize,
        );
      }
      _refresh();
    } catch (error) {
      if (mounted) _showError('Could not save food: $error');
    }
  }

  Future<void> _editTarget({Map<String, dynamic>? existing}) async {
    final repo = ref.read(nutritionRepositoryProvider);
    if (repo == null) return;
    final result = await showDialog<_TargetFormResult>(
      context: context,
      builder: (_) => _TargetDialog(existing: existing),
    );
    if (result == null) return;
    try {
      await repo.saveTarget(
        effectiveFrom: _selectedDay,
        calories: result.calories,
        proteinG: result.protein,
        carbsG: result.carbs,
        fatG: result.fat,
        fiberG: result.fiber,
      );
      _refresh();
    } catch (error) {
      if (mounted) _showError('Could not save nutrition target: $error');
    }
  }

  Future<void> _deleteFood(String id) async {
    final repo = ref.read(nutritionRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.deleteFood(id);
      _refresh();
    } catch (error) {
      if (mounted) _showError('Could not delete food: $error');
    }
  }

  Future<void> _copyYesterdayMeals() async {
    if (_copyingYesterday) return;
    final repo = ref.read(nutritionRepositoryProvider);
    if (repo == null) return;
    setState(() => _copyingYesterday = true);
    try {
      final count = await repo.copyDayMeals(
        fromDay: _selectedDay.subtract(const Duration(days: 1)),
        toDay: _selectedDay,
      );
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 0
                ? 'No meals logged on the previous day.'
                : 'Copied $count meal entries from previous day.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) _showError('Could not copy meals: $error');
    } finally {
      if (mounted) setState(() => _copyingYesterday = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addWater(int ml) async {
    final repo = ref.read(nutritionRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.addWater(day: _selectedDay, amountMl: ml);
      _refresh();
    } catch (error) {
      if (mounted) _showError('Could not log water: $error');
    }
  }

  Future<void> _saveMealTemplate(Map<String, dynamic> food) async {
    final repo = ref.read(nutritionRepositoryProvider);
    if (repo == null) return;
    try {
      await repo.saveMealTemplate(
        name: '${food['food_name']}',
        mealType: '${food['meal_type'] ?? 'snack'}',
        calories: (food['calories'] as num?)?.toInt() ?? 0,
        proteinG: (food['protein_g'] as num?)?.toDouble() ?? 0,
        carbsG: (food['carbs_g'] as num?)?.toDouble() ?? 0,
        fatG: (food['fat_g'] as num?)?.toDouble() ?? 0,
        fiberG: (food['fiber_g'] as num?)?.toDouble() ?? 0,
        servingSize: '${food['serving_size'] ?? '1 meal'}',
      );
      if (mounted) {
        final strings = AppStrings.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              strings.isArabic
                  ? 'تم حفظ الوجبة في وجباتك المفضلة.'
                  : 'Saved to your meal templates.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) _showError('Could not save meal template: $error');
    }
  }

  Future<void> _openSavedMeals() async {
    final repo = ref.read(nutritionRepositoryProvider);
    if (repo == null) return;
    final strings = AppStrings.of(context);
    try {
      final templates = await repo.getSavedMeals();
      if (!mounted) return;
      final selected = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(strings.savedMealsTitle),
          content: SizedBox(
            width: 400,
            child: templates.isEmpty
                ? Text(
                    strings.isArabic
                        ? 'لا توجد وجبات محفوظة بعد. اضغط على أيقونة الحفظ بجانب أي وجبة لإضافتها هنا.'
                        : 'No saved meals yet. Tap the bookmark icon on any logged meal to save it.',
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: templates.length,
                    itemBuilder: (_, i) {
                      final meal = templates[i];
                      return ListTile(
                        title: Text('${meal['name']}'),
                        subtitle: Text(
                          '${meal['calories']} kcal • P ${(meal['protein_g'] as num).toStringAsFixed(0)}g',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            await repo.deleteSavedMeal(meal['id'] as String);
                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }
                          },
                        ),
                        onTap: () => Navigator.pop(dialogContext, meal),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(strings.close),
            ),
          ],
        ),
      );
      if (selected == null) return;
      await repo.addFood(
        consumedAt: DateTime(
          _selectedDay.year,
          _selectedDay.month,
          _selectedDay.day,
          TimeOfDay.now().hour,
          TimeOfDay.now().minute,
        ),
        foodName: '${selected['name']}',
        mealType: '${selected['meal_type'] ?? 'lunch'}',
        calories: (selected['calories'] as num?)?.toInt() ?? 0,
        proteinG: (selected['protein_g'] as num?)?.toDouble() ?? 0,
        carbsG: (selected['carbs_g'] as num?)?.toDouble() ?? 0,
        fatG: (selected['fat_g'] as num?)?.toDouble() ?? 0,
        fiberG: (selected['fiber_g'] as num?)?.toDouble() ?? 0,
        servingSize: '${selected['serving_size'] ?? '1 meal'}',
      );
      _refresh();
    } catch (error) {
      if (mounted) _showError('Could not load saved meals: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final dayAsync = ref.watch(nutritionDayProvider(_selectedDay));
    final strings = AppStrings.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.nutritionTitle),
        actions: [
          IconButton(
            onPressed: _openSavedMeals,
            icon: const Icon(Icons.bookmarks_outlined),
            tooltip: strings.savedMealsTitle,
          ),
          IconButton(
            onPressed: () => context.push('/foods'),
            icon: const Icon(Icons.search_rounded),
            tooltip: strings.foodDatabase,
          ),
          IconButton(
            onPressed: () => context.push('/nutrition-coach'),
            icon: const Icon(Icons.auto_awesome_rounded),
            tooltip: strings.smartCoachTitle,
          ),
          IconButton(
            onPressed: () => _editTarget(existing: dayAsync.value?.target),
            icon: const Icon(Icons.tune),
            tooltip: strings.isArabic ? 'تعديل الأهداف' : 'Set targets',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditFood(),
        icon: const Icon(Icons.add),
        label: Text(strings.addFood),
      ),
      body: dayAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: FilledButton.icon(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ),
        data: (day) => RefreshIndicator(
          onRefresh: () =>
              ref.refresh(nutritionDayProvider(_selectedDay).future),
          child: FitForgePage(
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                FitForgeSectionTitle(
                  title: strings.fuelTrainingTitle,
                  subtitle: strings.fuelTrainingSubtitle,
                ),
                const SizedBox(height: 18),
                _DaySelector(
                  day: _selectedDay,
                  onPrevious: () => _changeDay(-1),
                  onNext: () => _changeDay(1),
                ),
                const SizedBox(height: 16),
                _SummaryCard(
                  day: day,
                  onSetTarget: () => _editTarget(existing: day.target),
                ),
                const SizedBox(height: 14),
                _WaterTrackerCard(waterMl: day.waterMl, onAddWater: _addWater),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      strings.isArabic ? 'الوجبات المسجلة' : 'Meals logged',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TextButton.icon(
                          onPressed: _copyingYesterday
                              ? null
                              : _copyYesterdayMeals,
                          icon: const Icon(Icons.copy_all_outlined, size: 18),
                          label: Text(strings.copyYesterday),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          strings.isArabic
                              ? '${day.logs.length} وجبات'
                              : '${day.logs.length} entries',
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (day.logs.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.isArabic
                                ? 'لم تسجّل أي وجبات لهذا اليوم بعد.'
                                : 'No food logged for this day yet.',
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () => context.push('/foods'),
                                icon: const Icon(Icons.search_rounded),
                                label: Text(
                                  strings.isArabic
                                      ? 'تصفح الأطعمة'
                                      : 'Browse food catalog',
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () =>
                                    context.push('/nutrition-coach'),
                                icon: const Icon(Icons.auto_awesome_rounded),
                                label: Text(strings.smartCoachTitle),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...day.logs.map((food) {
                    final meal = NutritionRepository.formatMealTypeLabel(
                      food['meal_type'] as String?,
                    );
                    final calories = (food['calories'] as num?)?.toInt() ?? 0;
                    final protein =
                        (food['protein_g'] as num?)?.toDouble() ?? 0;
                    final carbs = (food['carbs_g'] as num?)?.toDouble() ?? 0;
                    final fat = (food['fat_g'] as num?)?.toDouble() ?? 0;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        title: Text(
                          '${food['food_name']}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '$meal • ${food['serving_size'] ?? ''}\nP ${protein.toStringAsFixed(0)}g • C ${carbs.toStringAsFixed(0)}g • F ${fat.toStringAsFixed(0)}g',
                        ),
                        isThreeLine: true,
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$calories kcal',
                              style: const TextStyle(
                                color: FitForgeColors.lime,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            IconButton(
                              tooltip: strings.savedMealsTitle,
                              onPressed: () => _saveMealTemplate(food),
                              icon: const Icon(Icons.bookmark_add_outlined),
                            ),
                            IconButton(
                              tooltip: 'Edit',
                              onPressed: () => _addOrEditFood(existing: food),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: 'Delete',
                              onPressed: () =>
                                  _deleteFood(food['id'] as String),
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                const SizedBox(height: 72),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DaySelector extends StatelessWidget {
  const _DaySelector({
    required this.day,
    required this.onPrevious,
    required this.onNext,
  });
  final DateTime day;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final isToday = DateUtils.isSameDay(day, DateTime.now());
    final label = isToday ? 'Today' : '${day.day}/${day.month}/${day.year}';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(onPressed: onPrevious, icon: const Icon(Icons.chevron_left)),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
        ),
        IconButton(onPressed: onNext, icon: const Icon(Icons.chevron_right)),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.day, required this.onSetTarget});
  final NutritionDay day;
  final VoidCallback onSetTarget;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final ar = strings.isArabic;
    final remaining = day.remainingCalories;
    final shares = day.macroEnergyShares;
    return Card(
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
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${day.calories} ${ar ? 'سعرة' : 'kcal'}'),
                    if (remaining != null)
                      Text(
                        remaining >= 0
                            ? (ar
                                  ? '$remaining سعرة متبقية'
                                  : '$remaining kcal left')
                            : (ar
                                  ? '${remaining.abs()} سعرة زائدة'
                                  : '${remaining.abs()} kcal over'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: remaining >= 0
                              ? FitForgeColors.mint
                              : const Color(0xFFFF9E80),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            if (day.calories > 0) ...[
              const SizedBox(height: 6),
              Text(
                '${ar ? 'توزيع الطاقة' : 'Energy split'}: P ${shares.proteinPct.toStringAsFixed(0)}% • C ${shares.carbsPct.toStringAsFixed(0)}% • F ${shares.fatPct.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 12,
                  color: FitForgeColors.muted,
                ),
              ),
            ],
            const SizedBox(height: 16),
            _MacroProgress(
              label: ar ? 'السعرات' : 'Calories',
              consumed: day.calories.toDouble(),
              target: day.targetCalories?.toDouble(),
              unit: ar ? 'سعرة' : 'kcal',
            ),
            _MacroProgress(
              label: ar ? 'البروتين' : 'Protein',
              consumed: day.protein,
              target: day.targetProtein?.toDouble(),
              unit: ar ? 'غ' : 'g',
            ),
            _MacroProgress(
              label: ar ? 'الكربوهيدرات' : 'Carbs',
              consumed: day.carbs,
              target: day.targetCarbs?.toDouble(),
              unit: ar ? 'غ' : 'g',
            ),
            _MacroProgress(
              label: ar ? 'الدهون' : 'Fat',
              consumed: day.fat,
              target: day.targetFat?.toDouble(),
              unit: ar ? 'غ' : 'g',
            ),
            if (day.fiber > 0)
              _MacroProgress(
                label: ar ? 'الألياف' : 'Fiber',
                consumed: day.fiber,
                target: day.targetFiber?.toDouble(),
                unit: ar ? 'غ' : 'g',
              ),
            if (day.targetFiber != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  ar
                      ? 'هدف الألياف اليومي: ${day.targetFiber!.toStringAsFixed(0)} غ'
                      : 'Daily fiber goal: ${day.targetFiber!.toStringAsFixed(0)} g',
                  style: const TextStyle(color: FitForgeColors.muted),
                ),
              ),
            if (day.target == null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TextButton.icon(
                  onPressed: onSetTarget,
                  icon: const Icon(Icons.flag_outlined),
                  label: Text(
                    ar ? 'حدّد أهدافك اليومية' : 'Set your daily targets',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _WaterTrackerCard extends StatelessWidget {
  const _WaterTrackerCard({required this.waterMl, required this.onAddWater});

  final int waterMl;
  final ValueChanged<int> onAddWater;

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    const goalMl = 2500;
    final ratio = (waterMl / goalMl).clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.water_drop_outlined,
                      color: FitForgeColors.mint,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      strings.waterTrackerTitle,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Text('$waterMl / $goalMl ml'),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: ratio,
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
    );
  }
}

class _MacroProgress extends StatelessWidget {
  const _MacroProgress({
    required this.label,
    required this.consumed,
    required this.target,
    required this.unit,
  });
  final String label;
  final double consumed;
  final double? target;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final ratio = target == null || target! <= 0
        ? 0.0
        : (consumed / target!).clamp(0.0, 1.0);
    final targetText = target == null
        ? 'No target'
        : '${target!.toStringAsFixed(0)} $unit';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Text('${consumed.toStringAsFixed(0)} / $targetText'),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: target == null ? 0.0 : ratio),
        ],
      ),
    );
  }
}

class _FoodFormResult {
  const _FoodFormResult({
    required this.foodName,
    required this.mealType,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.servingSize,
    required this.time,
  });
  final String foodName;
  final String mealType;
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final String servingSize;
  final TimeOfDay time;
}

class _FoodDialog extends StatefulWidget {
  const _FoodDialog({this.existing});
  final Map<String, dynamic>? existing;

  @override
  State<_FoodDialog> createState() => _FoodDialogState();
}

class _FoodDialogState extends State<_FoodDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _calories;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;
  late final TextEditingController _serving;
  late String _mealType;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?['food_name'] as String? ?? '');
    _calories = TextEditingController(
      text: e?['calories'] != null ? '${e!['calories']}' : '',
    );
    _protein = TextEditingController(
      text: e?['protein_g'] != null ? '${e!['protein_g']}' : '',
    );
    _carbs = TextEditingController(
      text: e?['carbs_g'] != null ? '${e!['carbs_g']}' : '',
    );
    _fat = TextEditingController(
      text: e?['fat_g'] != null ? '${e!['fat_g']}' : '',
    );
    _serving = TextEditingController(
      text: e?['serving_size'] as String? ?? '1 serving',
    );
    _mealType = NutritionRepository.normalizeMealType(
      e?['meal_type'] as String? ?? 'snack',
    );
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _calories,
      _protein,
      _carbs,
      _fat,
      _serving,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add food' : 'Edit food'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Food name'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _mealType,
                decoration: const InputDecoration(labelText: 'Meal type'),
                items: NutritionRepository.mealLabels.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _mealType = v!),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _serving,
                decoration: const InputDecoration(labelText: 'Serving size'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _calories,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Calories'),
                validator: _numberValidator,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _protein,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Protein (g)'),
                validator: _doubleValidator,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _carbs,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Carbs (g)'),
                validator: _doubleValidator,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _fat,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Fat (g)'),
                validator: _doubleValidator,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _FoodFormResult(
                foodName: _name.text,
                mealType: _mealType,
                calories: int.parse(_calories.text.trim()),
                protein: double.parse(_protein.text.trim()),
                carbs: double.parse(_carbs.text.trim()),
                fat: double.parse(_fat.text.trim()),
                servingSize: _serving.text,
                time: TimeOfDay.now(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }

  String? _numberValidator(String? value) {
    final parsed = int.tryParse((value ?? '').trim());
    return parsed == null || parsed < 0 || parsed > 10000
        ? 'Enter 0–10000'
        : null;
  }

  String? _doubleValidator(String? value) {
    final parsed = double.tryParse((value ?? '').trim());
    return parsed == null || parsed < 0 || parsed > 1000
        ? 'Enter 0–1000'
        : null;
  }
}

class _TargetFormResult {
  const _TargetFormResult({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
  });
  final int calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
}

class _TargetDialog extends StatefulWidget {
  const _TargetDialog({this.existing});
  final Map<String, dynamic>? existing;

  @override
  State<_TargetDialog> createState() => _TargetDialogState();
}

class _TargetDialogState extends State<_TargetDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _calories;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;
  late final TextEditingController _fiber;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _calories = TextEditingController(
      text: e?['calories'] != null ? '${e!['calories']}' : '',
    );
    _protein = TextEditingController(
      text: e?['protein_g'] != null ? '${e!['protein_g']}' : '',
    );
    _carbs = TextEditingController(
      text: e?['carbs_g'] != null ? '${e!['carbs_g']}' : '',
    );
    _fat = TextEditingController(
      text: e?['fat_g'] != null ? '${e!['fat_g']}' : '',
    );
    _fiber = TextEditingController(
      text: e?['fiber_g'] != null ? '${e!['fiber_g']}' : '30',
    );
  }

  @override
  void dispose() {
    for (final controller in [_calories, _protein, _carbs, _fat, _fiber]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _validate(String? value) {
    final parsed = double.tryParse((value ?? '').trim());
    return parsed == null || parsed < 0 || parsed > 1000
        ? 'Enter 0–1000'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Daily nutrition targets'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _calories,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Calories'),
                validator: (v) {
                  final parsed = int.tryParse((v ?? '').trim());
                  return parsed == null || parsed < 500 || parsed > 15000
                      ? 'Enter 500–15000 kcal'
                      : null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _protein,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Protein (g)'),
                validator: _validate,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _carbs,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Carbs (g)'),
                validator: _validate,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _fat,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Fat (g)'),
                validator: _validate,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _fiber,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Fiber (g)'),
                validator: _validate,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(
              context,
              _TargetFormResult(
                calories: int.parse(_calories.text.trim()),
                protein: double.parse(_protein.text.trim()),
                carbs: double.parse(_carbs.text.trim()),
                fat: double.parse(_fat.text.trim()),
                fiber: double.parse(_fiber.text.trim()),
              ),
            );
          },
          child: const Text('Save target'),
        ),
      ],
    );
  }
}
