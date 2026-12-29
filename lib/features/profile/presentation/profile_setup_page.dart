import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/responsive.dart';
import '../../../core/config/supabase_config.dart';
import '../../biometrics/data/biometrics_repository.dart';
import '../../dashboard/presentation/home_page.dart';
import '../data/profile_repository.dart';
import 'profile_providers.dart';

class ProfileSetupPage extends ConsumerStatefulWidget {
  const ProfileSetupPage({super.key, this.editing = false});

  final bool editing;

  @override
  ConsumerState<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends ConsumerState<ProfileSetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();
  final _avatarController = TextEditingController();

  DateTime? _dateOfBirth;
  String _unitSystem = 'metric';
  String _trainingLevel = 'beginner';
  String _goal = 'muscle_gain';
  String? _sex;
  double? _latestWeightKg;
  bool _saving = false;
  bool _loading = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    if (widget.editing) {
      _loadProfile();
    }
  }

  Future<void> _loadProfile() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(profileRepositoryProvider);
      if (repo == null) {
        throw StateError('Supabase is not configured.');
      }
      final profile = await repo.getCurrentProfile();
      final client = SupabaseConfig.client;
      final latestBiometrics = client == null
          ? null
          : await BiometricsRepository(client).getLatestMeasurement();
      if (!mounted) return;

      if (profile != null) {
        _nameController.text = '${profile['display_name'] ?? ''}';
        _avatarController.text = '${profile['avatar_url'] ?? ''}';
        _sex = profile['sex'] as String?;
        _unitSystem = profile['unit_system'] as String? ?? 'metric';
        _trainingLevel = profile['training_level'] as String? ?? 'beginner';
        _goal = profile['goal'] as String? ?? 'muscle_gain';
        final dob = profile['date_of_birth'] as String?;
        _dateOfBirth = dob == null ? null : DateTime.tryParse(dob);

        final heightCm = (profile['height_cm'] as num?)?.toDouble();
        if (heightCm != null && heightCm > 0) {
          final displayHeight = _unitSystem == 'imperial'
              ? ProfileUnits.cmToInches(heightCm)
              : heightCm;
          _heightController.text = displayHeight.toStringAsFixed(1);
        }
      }

      _latestWeightKg = (latestBiometrics?['weight_kg'] as num?)?.toDouble();
      if (_latestWeightKg != null && _latestWeightKg! > 0) {
        final displayWeight = _unitSystem == 'imperial'
            ? ProfileUnits.kgToLbs(_latestWeightKg!)
            : _latestWeightKg!;
        _weightController.text = displayWeight.toStringAsFixed(1);
      }

      setState(() => _loading = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = '$error';
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    _avatarController.dispose();
    super.dispose();
  }

  void _onUnitSystemChanged(String nextUnit) {
    if (nextUnit == _unitSystem) return;
    final rawHeight = double.tryParse(_heightController.text.trim());
    if (rawHeight != null && rawHeight > 0) {
      final converted = nextUnit == 'imperial'
          ? ProfileUnits.cmToInches(rawHeight)
          : ProfileUnits.inchesToCm(rawHeight);
      _heightController.text = converted.toStringAsFixed(1);
    }
    final rawWeight = double.tryParse(_weightController.text.trim());
    if (rawWeight != null && rawWeight > 0) {
      final converted = nextUnit == 'imperial'
          ? ProfileUnits.kgToLbs(rawWeight)
          : ProfileUnits.lbsToKg(rawWeight);
      _weightController.text = converted.toStringAsFixed(1);
    }
    setState(() => _unitSystem = nextUnit);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
      initialDate: _dateOfBirth ?? DateTime(2000),
    );
    if (picked != null) setState(() => _dateOfBirth = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final repo = ref.read(profileRepositoryProvider);
    if (repo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Supabase is not configured.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final enteredHeight = double.parse(_heightController.text.trim());
      final heightCm = _unitSystem == 'imperial'
          ? ProfileUnits.inchesToCm(enteredHeight)
          : enteredHeight;

      await repo.upsertProfile(
        displayName: _nameController.text,
        dateOfBirth: _dateOfBirth,
        sex: _sex,
        heightCm: double.parse(heightCm.toStringAsFixed(2)),
        unitSystem: _unitSystem,
        trainingLevel: _trainingLevel,
        goal: _goal,
        avatarUrl: _avatarController.text,
      );

      final weightText = _weightController.text.trim();
      if (weightText.isNotEmpty) {
        final enteredWeight = double.parse(weightText);
        final weightKg = _unitSystem == 'imperial'
            ? ProfileUnits.lbsToKg(enteredWeight)
            : enteredWeight;
        final changedSignificantly =
            _latestWeightKg == null ||
            (weightKg - _latestWeightKg!).abs() >= 0.05;
        final client = SupabaseConfig.client;
        if (changedSignificantly && client != null) {
          await BiometricsRepository(client).addMeasurement(
            measuredAt: DateTime.now(),
            weightKg: double.parse(weightKg.toStringAsFixed(2)),
          );
        }
      }

      ref.invalidate(currentProfileProvider);
      ref.invalidate(dashboardSnapshotProvider);

      if (!mounted) return;
      if (widget.editing) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Profile updated.')));
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/home');
        }
      } else {
        context.go('/home');
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save profile: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final age = _dateOfBirth == null
        ? null
        : ProfileUnits.calculateAge(_dateOfBirth!);
    final dobLabel = _dateOfBirth == null
        ? 'Select date of birth'
        : '${_dateOfBirth!.day}/${_dateOfBirth!.month}/${_dateOfBirth!.year} (Age $age)';
    final heightLabel = _unitSystem == 'imperial'
        ? 'Height (in)'
        : 'Height (cm)';
    final weightLabel = _unitSystem == 'imperial'
        ? 'Current weight (lb, optional)'
        : 'Current weight (kg, optional)';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.editing ? 'Profile' : 'Set up your profile'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Could not load profile.\n$_loadError',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _loadProfile,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              )
            : Form(
                key: _formKey,
                child: FitForgePage(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      FitForgeSectionTitle(
                        title: widget.editing
                            ? 'Your athlete profile'
                            : 'Tell us about you',
                        subtitle:
                            'Personalize your workouts, nutrition, and progress tracking.',
                      ),
                      const SizedBox(height: 20),
                      _ProfileAvatarHeader(
                        displayName: _nameController.text,
                        avatarUrl: _avatarController.text,
                        goal: _goal,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _nameController,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Display name',
                        ),
                        validator: ProfileValidator.validateDisplayName,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _avatarController,
                        keyboardType: TextInputType.url,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Avatar image URL (optional)',
                          hintText: 'https://...',
                        ),
                        validator: ProfileValidator.validateAvatarUrl,
                      ),
                      const SizedBox(height: 12),
                      Card(
                        child: ListTile(
                          title: const Text('Date of birth'),
                          subtitle: Text(dobLabel),
                          trailing: const Icon(Icons.calendar_today),
                          onTap: _pickDate,
                        ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _unitSystem,
                        decoration: const InputDecoration(labelText: 'Units'),
                        items: const [
                          DropdownMenuItem(
                            value: 'metric',
                            child: Text('Metric (kg / cm)'),
                          ),
                          DropdownMenuItem(
                            value: 'imperial',
                            child: Text('Imperial (lb / in)'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) _onUnitSystemChanged(value);
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _heightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(labelText: heightLabel),
                        validator: (value) => ProfileValidator.validateHeight(
                          value,
                          unitSystem: _unitSystem,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(labelText: weightLabel),
                        validator: (value) =>
                            ProfileValidator.validateOptionalWeight(
                              value,
                              unitSystem: _unitSystem,
                            ),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _sex,
                        decoration: const InputDecoration(labelText: 'Sex'),
                        items: const [
                          DropdownMenuItem(value: 'male', child: Text('Male')),
                          DropdownMenuItem(
                            value: 'female',
                            child: Text('Female'),
                          ),
                          DropdownMenuItem(
                            value: 'other',
                            child: Text('Other'),
                          ),
                          DropdownMenuItem(
                            value: 'prefer_not_to_say',
                            child: Text('Prefer not to say'),
                          ),
                        ],
                        onChanged: (value) => setState(() => _sex = value),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _trainingLevel,
                        decoration: const InputDecoration(
                          labelText: 'Training level',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'beginner',
                            child: Text('Beginner'),
                          ),
                          DropdownMenuItem(
                            value: 'intermediate',
                            child: Text('Intermediate'),
                          ),
                          DropdownMenuItem(
                            value: 'advanced',
                            child: Text('Advanced'),
                          ),
                        ],
                        onChanged: (value) =>
                            setState(() => _trainingLevel = value!),
                      ),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _goal,
                        decoration: const InputDecoration(
                          labelText: 'Primary goal',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'muscle_gain',
                            child: Text('Build muscle'),
                          ),
                          DropdownMenuItem(
                            value: 'fat_loss',
                            child: Text('Lose fat'),
                          ),
                          DropdownMenuItem(
                            value: 'recomposition',
                            child: Text('Body recomposition'),
                          ),
                          DropdownMenuItem(
                            value: 'maintenance',
                            child: Text('Maintain'),
                          ),
                          DropdownMenuItem(
                            value: 'performance',
                            child: Text('Performance'),
                          ),
                        ],
                        onChanged: (value) => setState(() => _goal = value!),
                      ),
                      const SizedBox(height: 28),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                widget.editing ? 'Save changes' : 'Continue',
                              ),
                      ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _ProfileAvatarHeader extends StatelessWidget {
  const _ProfileAvatarHeader({
    required this.displayName,
    required this.avatarUrl,
    required this.goal,
  });

  final String displayName;
  final String avatarUrl;
  final String goal;

  @override
  Widget build(BuildContext context) {
    final cleanName = displayName.trim();
    final initial = cleanName.isEmpty ? 'F' : cleanName[0].toUpperCase();
    final validUrl =
        ProfileValidator.validateAvatarUrl(avatarUrl) == null &&
        avatarUrl.trim().isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: const Color(0xFF2C3B18),
              foregroundImage: validUrl ? NetworkImage(avatarUrl.trim()) : null,
              onForegroundImageError: validUrl ? (_, _) {} : null,
              child: Text(
                initial,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: FitForgeColors.lime,
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    cleanName.isEmpty ? 'FitForge Athlete' : cleanName,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _goalLabel(goal),
                    style: const TextStyle(color: FitForgeColors.muted),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _goalLabel(String goal) => switch (goal) {
    'muscle_gain' => 'Build muscle',
    'fat_loss' => 'Lose fat',
    'recomposition' => 'Body recomposition',
    'maintenance' => 'Maintain',
    'performance' => 'Performance',
    _ => 'Fitness',
  };
}
