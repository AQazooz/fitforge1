import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../app/locale_provider.dart';
import '../../../app/responsive.dart';
import '../../../core/config/env.dart';
import '../../../core/config/supabase_config.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../workouts/data/progress_repository.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    final strings = AppStrings.of(context);
    final controller = TextEditingController();
    final nextPassword = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.changePassword),
        content: TextField(
          controller: controller,
          obscureText: true,
          decoration: InputDecoration(labelText: strings.newPasswordLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(strings.save),
          ),
        ],
      ),
    );
    controller.dispose();
    if (nextPassword == null || nextPassword.length < 6) return;
    try {
      await ref.read(authControllerProvider).updatePassword(nextPassword);
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.passwordUpdated)));
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.friendlyAuthError(error))),
        );
      }
    }
  }

  Future<void> _exportWorkoutsCsv(BuildContext context) async {
    final strings = AppStrings.of(context);
    final client = SupabaseConfig.client;
    if (client == null || client.auth.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.isArabic
                ? 'سجّل الدخول لتصدير بياناتك.'
                : 'Sign in to export your workout data.',
          ),
        ),
      );
      return;
    }
    try {
      final history = await ProgressRepository(client).getHistory(limit: 100);
      final csv = ProgressSummary.workoutsToCsv(history);
      await Clipboard.setData(ClipboardData(text: csv));
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(strings.exportCsvTitle),
          content: SingleChildScrollView(
            child: SelectableText(
              csv.length > 1500 ? '${csv.substring(0, 1500)}\n...' : csv,
              style: const TextStyle(fontSize: 12),
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(strings.done),
            ),
          ],
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export failed: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final isArabic = locale.languageCode == 'ar';

    return Scaffold(
      appBar: AppBar(title: Text(isArabic ? 'الإعدادات' : 'Settings')),
      body: FitForgePage(
        child: ListView(
          shrinkWrap: true,
          children: [
            FitForgeSectionTitle(
              title: isArabic ? 'تخصيص التطبيق' : 'App preferences',
              subtitle: isArabic
                  ? 'إدارة اللغة، الملف الشخصي، وحالة الاتصال.'
                  : 'Manage language, profile, and connection status.',
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isArabic
                          ? 'اللغة واتجاه الواجهة'
                          : 'Language & direction',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'ar',
                          label: Text('العربية (RTL)'),
                        ),
                        ButtonSegment(
                          value: 'en',
                          label: Text('English (LTR)'),
                        ),
                      ],
                      selected: {locale.languageCode},
                      onSelectionChanged: (selection) {
                        ref
                            .read(localeProvider.notifier)
                            .setLocale(Locale(selection.first));
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(
                      Icons.person_outline_rounded,
                      color: FitForgeColors.lime,
                    ),
                    title: Text(isArabic ? 'الملف الشخصي' : 'Athlete profile'),
                    subtitle: Text(
                      isArabic
                          ? 'تعديل البيانات والأهداف والوحدات'
                          : 'Edit details, goals, and units',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/profile'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.monitor_weight_outlined,
                      color: FitForgeColors.lime,
                    ),
                    title: Text(isArabic ? 'القياسات الحيوية' : 'Body metrics'),
                    subtitle: Text(
                      isArabic
                          ? 'سجل الوزن ونسبة الدهون والقياسات'
                          : 'Track weight, body fat, and measurements',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/biometrics'),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.lock_reset_outlined,
                      color: FitForgeColors.lime,
                    ),
                    title: Text(AppStrings.of(context).changePassword),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _changePassword(context, ref),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(
                      Icons.download_outlined,
                      color: FitForgeColors.mint,
                    ),
                    title: Text(AppStrings.of(context).exportCsvTitle),
                    subtitle: Text(
                      isArabic
                          ? 'نسخ سجل تمارينك بصيغة CSV'
                          : 'Copy workout logs in CSV format',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _exportWorkoutsCsv(context),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                leading: const Icon(
                  Icons.cloud_done_outlined,
                  color: FitForgeColors.mint,
                ),
                title: Text(isArabic ? 'حالة الخادم' : 'Backend status'),
                subtitle: Text(
                  AppEnv.isConfigured
                      ? (isArabic
                            ? 'متصل بـ Supabase عبر --dart-define'
                            : 'Configured via --dart-define')
                      : (isArabic
                            ? 'وضع المعاينة أو بدون تهيئة مفاتيح'
                            : 'Preview / unconfigured mode'),
                ),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: () async {
                await ref.read(authControllerProvider).signOut();
                if (context.mounted) context.go('/login');
              },
              icon: const Icon(Icons.logout),
              label: Text(isArabic ? 'تسجيل الخروج' : 'Sign out'),
            ),
          ],
        ),
      ),
    );
  }
}
