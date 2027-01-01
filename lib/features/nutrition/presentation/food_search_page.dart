import 'package:flutter/material.dart';

import '../../../app/l10n.dart';
import '../../../core/config/supabase_config.dart';
import '../data/food_catalog_repository.dart';
import '../data/nutrition_repository.dart';

class FoodSearchPage extends StatefulWidget {
  const FoodSearchPage({super.key});

  @override
  State<FoodSearchPage> createState() => _FoodSearchPageState();
}

class _FoodSearchPageState extends State<FoodSearchPage> {
  FoodCatalogRepository? _catalog;
  NutritionRepository? _nutrition;
  final _search = TextEditingController();
  String _selectedCategory = 'all';
  Future<List<Map<String, dynamic>>>? _results;

  static const _categories = [
    'all',
    'protein',
    'carbs',
    'meals',
    'dairy',
    'fats',
    'fruit',
    'legumes',
  ];

  @override
  void initState() {
    super.initState();
    final client = SupabaseConfig.client;
    if (client != null) {
      _catalog = FoodCatalogRepository(client);
      _nutrition = NutritionRepository(client);
      _results = _catalog!.search('');
    } else {
      _results = Future.error(StateError('Supabase is not configured.'));
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _runSearch() {
    final catalog = _catalog;
    if (catalog == null) return;
    setState(
      () =>
          _results = catalog.search(_search.text, category: _selectedCategory),
    );
  }

  Future<void> _createCustomFood() async {
    final catalog = _catalog;
    if (catalog == null) return;
    final strings = AppStrings.of(context);
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _CustomFoodDialog(strings: strings),
    );
    if (result == null) return;
    try {
      await catalog.createCustomFood(
        name: result['name'] as String,
        category: result['category'] as String,
        servingSize: result['serving_size'] as String,
        calories: result['calories'] as int,
        proteinG: result['protein_g'] as double,
        carbsG: result['carbs_g'] as double,
        fatG: result['fat_g'] as double,
        fiberG: result['fiber_g'] as double,
      );
      _runSearch();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create food: $error')),
        );
      }
    }
  }

  Future<void> _addFood(Map<String, dynamic> food) async {
    final nutrition = _nutrition;
    if (nutrition == null) return;
    final selection = await showDialog<({double servings, String mealType})>(
      context: context,
      builder: (_) => const _ServingDialog(),
    );
    if (selection == null || selection.servings <= 0) return;

    try {
      final factor = selection.servings;
      await nutrition.addFood(
        consumedAt: DateTime.now(),
        foodName:
            '${food['name']} (${factor.toStringAsFixed(factor.truncateToDouble() == factor ? 0 : 1)} serving)',
        mealType: selection.mealType,
        calories: ((food['calories'] as num).toDouble() * factor).round(),
        proteinG: (food['protein_g'] as num).toDouble() * factor,
        carbsG: (food['carbs_g'] as num).toDouble() * factor,
        fatG: (food['fat_g'] as num).toDouble() * factor,
        fiberG: ((food['fiber_g'] as num?)?.toDouble() ?? 0) * factor,
        servingSize: '${food['serving_size']} × ${factor.toStringAsFixed(1)}',
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Food added to today.')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not add food: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(strings.foodDatabase)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createCustomFood,
        icon: const Icon(Icons.add),
        label: Text(strings.createCustomFood),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _runSearch(),
                  decoration: InputDecoration(
                    labelText: strings.isArabic
                        ? 'ابحث عن طعام'
                        : 'Search food',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      onPressed: _runSearch,
                      icon: const Icon(Icons.arrow_forward),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories
                        .map(
                          (cat) => Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: ChoiceChip(
                              label: Text(cat),
                              selected: _selectedCategory == cat,
                              onSelected: (_) {
                                setState(() => _selectedCategory = cat);
                                _runSearch();
                              },
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Map<String, dynamic>>>(
              future: _results,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: FilledButton.icon(
                      onPressed: _runSearch,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  );
                }

                final foods = snapshot.data ?? const <Map<String, dynamic>>[];
                if (foods.isEmpty) {
                  return const Center(child: Text('No foods found.'));
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: foods.length,
                  itemBuilder: (context, index) {
                    final food = foods[index];
                    return Card(
                      child: ListTile(
                        title: Text('${food['name']}'),
                        subtitle: Text(
                          '${food['serving_size']} • '
                          '${(food['calories'] as num).toInt()} kcal • '
                          '${(food['protein_g'] as num).toStringAsFixed(0)}g protein',
                        ),
                        trailing: const Icon(Icons.add_circle_outline),
                        onTap: () => _addFood(food),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ServingDialog extends StatefulWidget {
  const _ServingDialog();

  @override
  State<_ServingDialog> createState() => _ServingDialogState();
}

class _ServingDialogState extends State<_ServingDialog> {
  final _controller = TextEditingController(text: '1');
  String _mealType = 'snack';

  static const _mealOptions = <String, String>{
    'breakfast': 'Breakfast',
    'lunch': 'Lunch',
    'dinner': 'Dinner',
    'snack': 'Snack',
    'pre_workout': 'Pre-workout',
    'post_workout': 'Post-workout',
  };

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('How many servings?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Servings'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: ['0.5', '1', '1.5', '2']
                .map(
                  (preset) => ActionChip(
                    label: Text('${preset}x'),
                    onPressed: () => setState(() => _controller.text = preset),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _mealType,
            decoration: const InputDecoration(labelText: 'Meal type'),
            items: _mealOptions.entries
                .map(
                  (entry) => DropdownMenuItem(
                    value: entry.key,
                    child: Text(entry.value),
                  ),
                )
                .toList(),
            onChanged: (value) => setState(() => _mealType = value!),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = double.tryParse(_controller.text);
            if (value == null || value <= 0) return;
            Navigator.pop(context, (servings: value, mealType: _mealType));
          },
          child: const Text('Add'),
        ),
      ],
    );
  }
}

class _CustomFoodDialog extends StatefulWidget {
  const _CustomFoodDialog({required this.strings});
  final AppStrings strings;

  @override
  State<_CustomFoodDialog> createState() => _CustomFoodDialogState();
}

class _CustomFoodDialogState extends State<_CustomFoodDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _serving = TextEditingController(text: '100 g');
  final _calories = TextEditingController();
  final _protein = TextEditingController();
  final _carbs = TextEditingController();
  final _fat = TextEditingController();
  final _fiber = TextEditingController(text: '0');
  String _category = 'meals';

  @override
  void dispose() {
    for (final c in [
      _name,
      _serving,
      _calories,
      _protein,
      _carbs,
      _fat,
      _fiber,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.strings.isArabic;
    return AlertDialog(
      title: Text(widget.strings.createCustomFood),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: InputDecoration(
                  labelText: ar ? 'اسم الصنف' : 'Food name',
                ),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? (ar ? 'مطلوب' : 'Required')
                    : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: InputDecoration(
                  labelText: ar ? 'التصنيف' : 'Category',
                ),
                items: const [
                  DropdownMenuItem(value: 'meals', child: Text('Meals')),
                  DropdownMenuItem(value: 'protein', child: Text('Protein')),
                  DropdownMenuItem(value: 'carbs', child: Text('Carbs')),
                  DropdownMenuItem(value: 'dairy', child: Text('Dairy')),
                  DropdownMenuItem(value: 'fats', child: Text('Fats')),
                  DropdownMenuItem(value: 'fruit', child: Text('Fruit')),
                ],
                onChanged: (v) => setState(() => _category = v ?? 'meals'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _serving,
                decoration: InputDecoration(
                  labelText: ar ? 'حجم الحصة' : 'Serving size',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _calories,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: ar ? 'السعرات' : 'Calories',
                ),
                validator: (v) => int.tryParse(v ?? '') == null
                    ? (ar ? 'رقم غير صحيح' : 'Invalid')
                    : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _protein,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'P (g)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _carbs,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'C (g)'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _fat,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(labelText: 'F (g)'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _fiber,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: ar ? 'الألياف (غ)' : 'Fiber (g)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              'name': _name.text.trim(),
              'category': _category,
              'serving_size': _serving.text.trim(),
              'calories': int.parse(_calories.text.trim()),
              'protein_g': double.tryParse(_protein.text.trim()) ?? 0,
              'carbs_g': double.tryParse(_carbs.text.trim()) ?? 0,
              'fat_g': double.tryParse(_fat.text.trim()) ?? 0,
              'fiber_g': double.tryParse(_fiber.text.trim()) ?? 0,
            });
          },
          child: Text(widget.strings.save),
        ),
      ],
    );
  }
}
