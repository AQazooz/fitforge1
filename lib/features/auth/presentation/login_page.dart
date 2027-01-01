import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/fitforge_theme.dart';
import '../../../app/l10n.dart';
import '../../../app/locale_provider.dart';
import '../../../core/config/env.dart';
import 'auth_controller.dart';
import 'auth_shell.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit(AppStrings strings) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      await ref
          .read(authControllerProvider)
          .signIn(email: _email.text, password: _password.text);
      if (mounted) context.go('/');
    } catch (error) {
      if (mounted) {
        setState(() => _error = strings.friendlyAuthError(error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword(AppStrings strings) async {
    final controller = TextEditingController(text: _email.text.trim());
    final confirmed = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(strings.resetPasswordTitle),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.emailAddress,
          decoration: InputDecoration(labelText: strings.emailLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: Text(strings.sendResetLink),
          ),
        ],
      ),
    );
    controller.dispose();
    if (confirmed == null || !confirmed.contains('@')) return;
    try {
      await ref.read(authControllerProvider).resetPassword(confirmed);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.resetPasswordSent)));
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = strings.friendlyAuthError(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return AuthShell(
      title: strings.loginHeroTitle,
      subtitle: strings.loginHeroSubtitle,
      languageLabel: strings.toggleLanguageLabel,
      languageTooltip: strings.toggleLanguageTooltip,
      onToggleLanguage: () => ref.read(localeProvider.notifier).toggle(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              strings.welcomeBack,
              style: Theme.of(
                context,
              ).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              strings.signInSubtitle,
              style: const TextStyle(color: FitForgeColors.muted),
            ),
            const SizedBox(height: 28),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: strings.emailLabel,
                prefixIcon: const Icon(Icons.mail_outline_rounded),
              ),
              validator: (value) => value == null || !value.contains('@')
                  ? strings.invalidEmail
                  : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              obscureText: true,
              decoration: InputDecoration(
                labelText: strings.passwordLabel,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
              ),
              validator: (value) => value == null || value.length < 6
                  ? strings.passwordTooShort
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 16),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _loading ? null : () => _submit(strings),
              child: _loading
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(strings.signIn),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _loading ? null : () => _forgotPassword(strings),
              child: Text(strings.forgotPassword),
            ),
            TextButton(
              onPressed: _loading ? null : () => context.go('/register'),
              child: Text(strings.createAnAccount),
            ),
            if (AppEnv.demoMode) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _loading ? null : () => context.go('/demo'),
                icon: const Icon(Icons.visibility_rounded),
                label: Text(strings.demoPreview),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
