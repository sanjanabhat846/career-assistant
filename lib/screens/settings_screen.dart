import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../repositories/auth_repository.dart';
import '../repositories/cloud_resume_repository.dart';
import '../services/locale_provider.dart';
import '../services/storage_service.dart';
import '../services/theme_provider.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Application settings screen for global themes, language localization,
/// accessible text scaling, reduced motion, and account sign-out.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final authProvider = context.read<AuthProvider?>();
    final storage = context.read<StorageService?>();
    final cloudRepo = context.read<CloudResumeRepository?>();
    if (authProvider == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.signOut),
        content: Text(l10n.signOutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.signOut),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      storage?.clear();
      await cloudRepo?.syncForUser(null);
      await authProvider.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final themeProvider = context.watch<ThemeProvider>();
    final localeProvider = context.watch<LocaleProvider?>();
    final authProvider = context.watch<AuthProvider?>();
    final userEmail = authProvider?.authUser?.email ??
        authProvider?.profile?.email ??
        'Not signed in';

    final textScaleOptions = [
      (scale: 1.0, label: l10n.textSmall),
      (scale: 1.15, label: l10n.textLarge),
      (scale: 1.3, label: l10n.textExtraLarge),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.appearance, style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    Semantics(
                      toggled: themeProvider.isDarkMode,
                      label: l10n.darkMode,
                      child: SwitchListTile(
                        title: Text(l10n.darkMode),
                        subtitle: Text(l10n.darkModeSubtitle),
                        secondary: Icon(
                          themeProvider.isDarkMode
                              ? Icons.dark_mode_outlined
                              : Icons.light_mode_outlined,
                        ),
                        value: themeProvider.isDarkMode,
                        onChanged: (value) => themeProvider.toggleTheme(value),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.themeMode, style: theme.textTheme.bodyMedium),
                          const SizedBox(height: 10),
                          SegmentedButton<ThemeMode>(
                            segments: [
                              ButtonSegment(
                                value: ThemeMode.light,
                                label: Text(l10n.light),
                              ),
                              ButtonSegment(
                                value: ThemeMode.dark,
                                label: Text(l10n.dark),
                              ),
                              ButtonSegment(
                                value: ThemeMode.system,
                                label: Text(l10n.system),
                              ),
                            ],
                            selected: {themeProvider.themeMode},
                            onSelectionChanged: (selection) {
                              if (selection.isNotEmpty) {
                                themeProvider.setThemeMode(selection.first);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(l10n.language, style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.languageSubtitle, style: theme.textTheme.bodySmall),
                    const SizedBox(height: 12),
                    AppDropdownField<String>(
                      value: localeProvider?.locale.languageCode ?? 'en',
                      label: l10n.language,
                      prefixIcon: Icons.language_outlined,
                      items: AppLocalizations.supportedLanguages
                          .map((lang) => lang.locale.languageCode)
                          .toList(),
                      itemLabel: (code) {
                        final match = AppLocalizations.supportedLanguages
                            .firstWhere((l) => l.locale.languageCode == code);
                        return '${match.nativeName} (${match.englishName})';
                      },
                      onChanged: (code) {
                        if (code != null) {
                          localeProvider?.setLocale(Locale(code));
                        }
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(l10n.accessibility, style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l10n.textSize, style: theme.textTheme.bodyMedium),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final opt in textScaleOptions)
                                ChoiceChip(
                                  label: Text(opt.label),
                                  selected: (themeProvider.textScaleFactor -
                                              opt.scale)
                                          .abs() <
                                      0.05,
                                  onSelected: (_) => themeProvider
                                      .setTextScaleFactor(opt.scale),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text(l10n.reduceMotion),
                      subtitle: Text(l10n.reduceMotionSubtitle),
                      secondary: const Icon(Icons.accessibility_new_outlined),
                      value: themeProvider.reduceMotion,
                      onChanged: themeProvider.setReduceMotion,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              Text(l10n.account, style: theme.textTheme.titleMedium),
              const SizedBox(height: 10),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.email_outlined),
                      title: Text(l10n.signedInEmail),
                      subtitle: Text(userEmail),
                    ),
                    const SizedBox(height: 12),
                    AppButton(
                      label: l10n.signOut,
                      icon: Icons.logout,
                      variant: AppButtonVariant.outlined,
                      fullWidth: true,
                      isLoading: authProvider?.isLoading ?? false,
                      onPressed: authProvider?.authUser == null
                          ? null
                          : () => _confirmSignOut(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
