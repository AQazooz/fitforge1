import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/locale_provider.dart';
import '../../../app/responsive.dart';
import '../../../core/config/env.dart';
import '../../auth/presentation/auth_controller.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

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
