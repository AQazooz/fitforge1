import 'dart:ui';

import 'package:flutter/material.dart';

import 'fitforge_theme.dart';

class FitForgeDockItem {
  const FitForgeDockItem({required this.icon, required this.label});

  final IconData icon;
  final String label;
}

/// Elevated floating capsule navigation dock inspired by Option C Studio.
class FitForgeFloatingNavDock extends StatelessWidget {
  const FitForgeFloatingNavDock({
    super.key = const Key('floating-nav-dock'),
    required this.selectedIndex,
    required this.onSelected,
    required this.items,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<FitForgeDockItem> items;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Container(
              height: 66,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              decoration: BoxDecoration(
                color: FitForgeColors.surface.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: FitForgeColors.outline.withValues(alpha: 0.9),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                children: List.generate(items.length, (index) {
                  final item = items[index];
                  final selected = index == selectedIndex;
                  return Expanded(
                    child: Semantics(
                      selected: selected,
                      button: true,
                      label: item.label,
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(22),
                          onTap: () => onSelected(index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              gradient: selected
                                  ? const LinearGradient(
                                      colors: [
                                        FitForgeColors.lime,
                                        FitForgeColors.coral,
                                      ],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    )
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 20,
                                  color: selected
                                      ? const Color(0xFF0A0E12)
                                      : FitForgeColors.muted,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: selected
                                        ? const Color(0xFF0A0E12)
                                        : FitForgeColors.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FitForgeExerciseMini {
  const FitForgeExerciseMini({required this.name, required this.scheme});

  final String name;
  final String scheme;
}

/// Action-first gym-floor workout hero card combining Option B telemetry with sleek Studio gradients.
class FitForgeCommandWorkoutCard extends StatelessWidget {
  const FitForgeCommandWorkoutCard({
    super.key,
    required this.planLabel,
    required this.planBadge,
    required this.planTitle,
    required this.durationLabel,
    required this.weightLabel,
    required this.startButtonLabel,
    required this.exercises,
    required this.onStartWorkout,
    required this.onTapCard,
  });

  final String planLabel;
  final String planBadge;
  final String planTitle;
  final String durationLabel;
  final String weightLabel;
  final String startButtonLabel;
  final List<FitForgeExerciseMini> exercises;
  final VoidCallback onStartWorkout;
  final VoidCallback onTapCard;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF172622), Color(0xFF121820)],
        ),
        border: Border.all(color: const Color(0xFF28423B)),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTapCard,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: FitForgeColors.coral.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            planLabel,
                            style: const TextStyle(
                              color: FitForgeColors.coral,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: FitForgeColors.surfaceStrong,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: FitForgeColors.outline),
                          ),
                          child: Text(
                            planBadge,
                            style: const TextStyle(
                              color: FitForgeColors.muted,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: FitForgeColors.surfaceStrong,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: FitForgeColors.outline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.monitor_weight_outlined,
                            size: 13,
                            color: FitForgeColors.mint,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            weightLabel,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        planTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      durationLabel,
                      style: const TextStyle(
                        color: FitForgeColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (exercises.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: List.generate(exercises.length, (i) {
                      final ex = exercises[i];
                      return Expanded(
                        child: Container(
                          margin: EdgeInsetsDirectional.only(
                            end: i == exercises.length - 1 ? 0 : 8,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: FitForgeColors.surfaceStrong.withValues(
                              alpha: 0.85,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: FitForgeColors.outline),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                ex.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: FitForgeColors.muted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                ex.scheme,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: FitForgeColors.text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: onStartWorkout,
                  icon: const Icon(Icons.bolt_rounded),
                  label: Text(startButtonLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FitForgeQuickChipAction {
  const FitForgeQuickChipAction({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;
}

/// Fast one-thumb log chips inspired by Option B.
class FitForgeQuickLogChipRow extends StatelessWidget {
  const FitForgeQuickLogChipRow({super.key, required this.actions});

  final List<FitForgeQuickChipAction> actions;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: actions.map((action) {
        return Material(
          color: FitForgeColors.surface,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: action.onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: FitForgeColors.outline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(action.icon, size: 16, color: action.accent),
                  const SizedBox(width: 6),
                  Text(
                    action.label,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: FitForgeColors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// 2-column Bento pair from Option C enhanced with Option B macro clarity & inline hydration trigger.
class FitForgeNutritionHydrationBento extends StatelessWidget {
  const FitForgeNutritionHydrationBento({
    super.key,
    required this.nutritionTitle,
    required this.caloriesText,
    required this.caloriesTargetText,
    required this.calorieProgress,
    required this.macroSummary,
    required this.hydrationTitle,
    required this.waterText,
    required this.waterTargetText,
    required this.waterProgress,
    required this.quickWaterLabel,
    required this.onTapNutrition,
    required this.onTapHydration,
    required this.onAddWater,
  });

  final String nutritionTitle;
  final String caloriesText;
  final String caloriesTargetText;
  final double calorieProgress;
  final String macroSummary;
  final String hydrationTitle;
  final String waterText;
  final String waterTargetText;
  final double waterProgress;
  final String quickWaterLabel;
  final VoidCallback onTapNutrition;
  final VoidCallback onTapHydration;
  final VoidCallback onAddWater;

  @override
  Widget build(BuildContext context) {
    final nutritionCard = Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTapNutrition,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      nutritionTitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.restaurant_rounded,
                    size: 16,
                    color: FitForgeColors.indigo,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                caloriesText,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                caloriesTargetText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: FitForgeColors.muted,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: calorieProgress.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: FitForgeColors.surfaceStrong,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    FitForgeColors.indigo,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                macroSummary,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: FitForgeColors.muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final hydrationCard = Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTapHydration,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      hydrationTitle,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.water_drop_rounded,
                    size: 16,
                    color: FitForgeColors.mint,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                waterText,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w900,
                  color: FitForgeColors.mint,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                waterTargetText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: FitForgeColors.muted,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: waterProgress.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: FitForgeColors.surfaceStrong,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    FitForgeColors.mint,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onAddWater,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    foregroundColor: FitForgeColors.mint,
                    side: BorderSide(
                      color: FitForgeColors.mint.withValues(alpha: 0.45),
                    ),
                    backgroundColor: FitForgeColors.mint.withValues(
                      alpha: 0.08,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    quickWaterLabel,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 310) {
          return Column(
            children: [
              nutritionCard,
              const SizedBox(height: 12),
              hydrationCard,
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: nutritionCard),
              const SizedBox(width: 12),
              Expanded(child: hydrationCard),
            ],
          ),
        );
      },
    );
  }
}

/// 14-day modular heatmap consistency tile inspired by Option C Studio.
class FitForgeConsistencyHeatmapCard extends StatelessWidget {
  const FitForgeConsistencyHeatmapCard({
    super.key,
    required this.title,
    required this.sessionsBadge,
    required this.windowLabel,
    required this.adherenceLabel,
    required this.activeDays,
    required this.onTap,
  });

  final String title;
  final String sessionsBadge;
  final String windowLabel;
  final String adherenceLabel;
  final List<int> activeDays;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.calendar_month_rounded,
                        size: 16,
                        color: FitForgeColors.coral,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: FitForgeColors.coral.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      sessionsBadge,
                      style: const TextStyle(
                        color: FitForgeColors.coral,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Column(
                children: [
                  Row(
                    children: List.generate(
                      7,
                      (i) => Expanded(child: _tile(i, activeDays)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: List.generate(
                      7,
                      (i) => Expanded(child: _tile(i + 7, activeDays)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    windowLabel,
                    style: const TextStyle(
                      color: FitForgeColors.muted,
                      fontSize: 11.5,
                    ),
                  ),
                  Text(
                    adherenceLabel,
                    style: const TextStyle(
                      color: FitForgeColors.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tile(int index, List<int> activeDays) {
    final intensity = index < activeDays.length ? activeDays[index] : 0;
    final Color color = switch (intensity) {
      3 => FitForgeColors.coral,
      2 => FitForgeColors.coral.withValues(alpha: 0.62),
      1 => FitForgeColors.indigo.withValues(alpha: 0.72),
      _ => FitForgeColors.surfaceStrong,
    };
    return AnimatedContainer(
      duration: Duration(milliseconds: 220 + (index * 16)),
      height: 22,
      margin: const EdgeInsets.symmetric(horizontal: 2.5),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(7),
        border: intensity == 0
            ? Border.all(color: FitForgeColors.outline.withValues(alpha: 0.7))
            : null,
      ),
    );
  }
}
