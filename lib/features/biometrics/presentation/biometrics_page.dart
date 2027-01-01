import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../app/responsive.dart';
import '../../../app/unit_converter.dart';
import '../../../core/config/supabase_config.dart';
import '../../profile/presentation/profile_providers.dart';
import '../data/biometrics_repository.dart';

class BiometricsPage extends ConsumerStatefulWidget {
  const BiometricsPage({super.key});

  @override
  ConsumerState<BiometricsPage> createState() => _BiometricsPageState();
}

class _BiometricsPageState extends ConsumerState<BiometricsPage> {
  BiometricsRepository? _repository;
  late Future<List<Map<String, dynamic>>> _history;

  @override
  void initState() {
    super.initState();
    final client = SupabaseConfig.client;
    if (client != null) {
      _repository = BiometricsRepository(client);
      _history = _repository!.getHistory();
    } else {
      _history = Future.error(StateError('Supabase is not configured.'));
    }
  }

  void _refresh() {
    final repo = _repository;
    if (repo == null) return;
    setState(() => _history = repo.getHistory());
  }

  Future<void> _addOrEdit({Map<String, dynamic>? existing}) async {
    final repo = _repository;
    if (repo == null) return;
    final unitSystem = ref.read(unitSystemProvider);
    final result = await showDialog<_MetricFormResult>(
      context: context,
      builder: (_) => _MetricDialog(existing: existing, unitSystem: unitSystem),
    );
    if (result == null) return;

    try {
      if (existing == null) {
        await repo.addMeasurement(
          measuredAt: result.date,
          weightKg: result.weightKg,
          bodyFatPct: result.bodyFatPct,
          muscleMassKg: result.muscleMassKg,
          waistCm: result.waistCm,
          notes: result.notes,
        );
      } else {
        await repo.updateMeasurement(
          id: existing['id'] as String,
          measuredAt: result.date,
          weightKg: result.weightKg,
          bodyFatPct: result.bodyFatPct,
          muscleMassKg: result.muscleMassKg,
          waistCm: result.waistCm,
          notes: result.notes,
        );
      }
      ref.invalidate(currentProfileProvider);
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save measurement: $error')),
        );
      }
    }
  }

  Future<void> _deleteMeasurement(String id) async {
    final repo = _repository;
    if (repo == null) return;
    final strings = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.isArabic ? 'حذف القياس؟' : 'Delete measurement?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await repo.deleteMeasurement(id);
      _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete measurement: $error')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final unitSystem = ref.watch(unitSystemProvider);
    final wUnit = UnitConverter.weightUnit(
      unitSystem,
      arabic: strings.isArabic,
    );
    final lUnit = UnitConverter.lengthUnit(
      unitSystem,
      arabic: strings.isArabic,
    );
    return Scaffold(
      appBar: AppBar(title: Text(strings.bodyMetrics)),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEdit(),
        icon: const Icon(Icons.add),
        label: Text(strings.addMeasurement),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _history,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: FilledButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: Text(strings.retry),
              ),
            );
          }

          final rows = snapshot.data ?? const <Map<String, dynamic>>[];
          if (rows.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async => _refresh(),
              child: FitForgePage(
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 140),
                    const Icon(Icons.monitor_weight_outlined, size: 64),
                    const SizedBox(height: 16),
                    Center(child: Text(strings.noMeasurementsSubtitle)),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: FitForgePage(
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: rows.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    final latest = rows.first;
                    final bf = (latest['body_fat_pct'] as num?)?.toDouble();
                    final waistCm = (latest['waist_cm'] as num?)?.toDouble();
                    final waistDisp = waistCm == null
                        ? null
                        : UnitConverter.cmToDisplay(waistCm, unitSystem);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FitForgeSectionTitle(
                            title: strings.bodyMetrics,
                            subtitle: strings.bodySnapshotSubtitle,
                          ),
                          if (bf != null || waistDisp != null) ...[
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              children: [
                                if (bf != null)
                                  Chip(
                                    avatar: const Icon(
                                      Icons.percent_rounded,
                                      size: 16,
                                      color: FitForgeColors.lime,
                                    ),
                                    label: Text(
                                      '${strings.bodyFatLabel}: ${bf.toStringAsFixed(1)}%',
                                    ),
                                  ),
                                if (waistDisp != null)
                                  Chip(
                                    avatar: const Icon(
                                      Icons.straighten_rounded,
                                      size: 16,
                                      color: FitForgeColors.mint,
                                    ),
                                    label: Text(
                                      '${strings.isArabic ? 'الخصر' : 'Waist'}: ${waistDisp.toStringAsFixed(1)} $lUnit',
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    );
                  }
                  final row = rows[index - 1];
                  final date = DateTime.tryParse(
                    '${row['measured_at']}',
                  )?.toLocal();
                  final title = date == null
                      ? strings.isArabic
                            ? 'قياس'
                            : 'Measurement'
                      : '${date.day}/${date.month}/${date.year}';
                  final wKg = (row['weight_kg'] as num?)?.toDouble();
                  final mKg = (row['muscle_mass_kg'] as num?)?.toDouble();
                  final wCm = (row['waist_cm'] as num?)?.toDouble();
                  final wText = wKg == null
                      ? '—'
                      : '${UnitConverter.kgToDisplay(wKg, unitSystem).toStringAsFixed(1)} $wUnit';
                  final mText = mKg == null
                      ? '—'
                      : '${UnitConverter.kgToDisplay(mKg, unitSystem).toStringAsFixed(1)} $wUnit';
                  final waistText = wCm == null
                      ? '—'
                      : '${UnitConverter.cmToDisplay(wCm, unitSystem).toStringAsFixed(1)} $lUnit';
                  return Card(
                    child: ListTile(
                      title: Text(title),
                      subtitle: Text(
                        '${strings.weightLabel} $wText • '
                        '${strings.bodyFatLabel} ${_value(row['body_fat_pct'], '%')} • '
                        '${strings.muscleLabel} $mText • '
                        '${strings.isArabic ? 'الخصر' : 'Waist'} $waistText',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: strings.edit,
                            onPressed: () => _addOrEdit(existing: row),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: strings.delete,
                            onPressed: () =>
                                _deleteMeasurement(row['id'] as String),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }

  static String _value(dynamic value, String suffix) {
    if (value == null) return '—';
    final parsed = value is num ? value.toDouble() : double.tryParse('$value');
    return parsed == null ? '—' : '${parsed.toStringAsFixed(1)}$suffix';
  }
}

class _MetricFormResult {
  const _MetricFormResult({
    required this.date,
    required this.weightKg,
    this.bodyFatPct,
    this.muscleMassKg,
    this.waistCm,
    this.notes,
  });

  final DateTime date;
  final double weightKg;
  final double? bodyFatPct;
  final double? muscleMassKg;
  final double? waistCm;
  final String? notes;
}

class _MetricDialog extends StatefulWidget {
  const _MetricDialog({this.existing, this.unitSystem = 'metric'});

  final Map<String, dynamic>? existing;
  final String unitSystem;

  @override
  State<_MetricDialog> createState() => _MetricDialogState();
}

class _MetricDialogState extends State<_MetricDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _weight;
  late final TextEditingController _bodyFat;
  late final TextEditingController _muscle;
  late final TextEditingController _waist;
  late final TextEditingController _notes;
  late DateTime _date;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _date =
        (e?['measured_at'] == null
            ? null
            : DateTime.tryParse('${e!['measured_at']}')?.toLocal()) ??
        DateTime.now();
    final wKg = (e?['weight_kg'] as num?)?.toDouble();
    final mKg = (e?['muscle_mass_kg'] as num?)?.toDouble();
    final wCm = (e?['waist_cm'] as num?)?.toDouble();
    _weight = TextEditingController(
      text: wKg == null
          ? ''
          : UnitConverter.kgToDisplay(
              wKg,
              widget.unitSystem,
            ).toStringAsFixed(1),
    );
    _bodyFat = TextEditingController(
      text: e?['body_fat_pct'] != null ? '${e!['body_fat_pct']}' : '',
    );
    _muscle = TextEditingController(
      text: mKg == null
          ? ''
          : UnitConverter.kgToDisplay(
              mKg,
              widget.unitSystem,
            ).toStringAsFixed(1),
    );
    _waist = TextEditingController(
      text: wCm == null
          ? ''
          : UnitConverter.cmToDisplay(
              wCm,
              widget.unitSystem,
            ).toStringAsFixed(1),
    );
    _notes = TextEditingController(text: e?['notes'] as String? ?? '');
  }

  @override
  void dispose() {
    for (final controller in [_weight, _bodyFat, _muscle, _waist, _notes]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _positive(String? value, {bool required = false, double? max}) {
    if (value == null || value.trim().isEmpty) {
      return required ? 'Required' : null;
    }
    final number = double.tryParse(value);
    if (number == null || number <= 0 || (max != null && number > max)) {
      return 'Enter a valid value';
    }
    return null;
  }

  String? _bodyFatValidator(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final number = double.tryParse(value);
    if (number == null || number < 0 || number > 100) {
      return 'Enter a percentage between 0 and 100';
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
      initialDate: _date,
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final ar = strings.isArabic;
    final wUnit = UnitConverter.weightUnit(widget.unitSystem, arabic: ar);
    final lUnit = UnitConverter.lengthUnit(widget.unitSystem, arabic: ar);
    return AlertDialog(
      title: Text(ar ? 'قياس الجسم' : 'Body measurement'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(ar ? 'التاريخ' : 'Date'),
                subtitle: Text('${_date.day}/${_date.month}/${_date.year}'),
                trailing: const Icon(Icons.calendar_today),
                onTap: _pickDate,
              ),
              TextFormField(
                controller: _weight,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${strings.weightLabel} ($wUnit)',
                ),
                validator: (value) => _positive(value, required: true),
              ),
              TextFormField(
                controller: _bodyFat,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${strings.bodyFatLabel} (%)',
                ),
                validator: _bodyFatValidator,
              ),
              TextFormField(
                controller: _muscle,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${strings.muscleLabel} ($wUnit)',
                ),
                validator: _positive,
              ),
              TextFormField(
                controller: _waist,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${ar ? 'محيط الخصر' : 'Waist'} ($lUnit)',
                ),
                validator: _positive,
              ),
              TextFormField(
                controller: _notes,
                decoration: InputDecoration(
                  labelText: ar ? 'ملاحظات' : 'Notes',
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(strings.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final rawWeight = double.parse(_weight.text);
            final rawMuscle = double.tryParse(_muscle.text);
            final rawWaist = double.tryParse(_waist.text);
            Navigator.pop(
              context,
              _MetricFormResult(
                date: _date,
                weightKg: UnitConverter.displayToKg(
                  rawWeight,
                  widget.unitSystem,
                ),
                bodyFatPct: double.tryParse(_bodyFat.text),
                muscleMassKg: rawMuscle == null
                    ? null
                    : UnitConverter.displayToKg(rawMuscle, widget.unitSystem),
                waistCm: rawWaist == null
                    ? null
                    : UnitConverter.displayToCm(rawWaist, widget.unitSystem),
                notes: _notes.text,
              ),
            );
          },
          child: Text(strings.save),
        ),
      ],
    );
  }
}
