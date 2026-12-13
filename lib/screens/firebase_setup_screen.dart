import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/firebase_config.dart';
import '../l10n/app_localizations.dart';
import '../repositories/auth_repository.dart';
import '../services/firebase_bootstrap.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Setup and diagnostic screen displayed by [AuthGate] when Firebase is not
/// configured for this build or the current desktop platform is unsupported.
class FirebaseSetupScreen extends StatelessWidget {
  const FirebaseSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider>();
    final isUnsupported = authProvider.isUnsupportedPlatform;
    final details =
        authProvider.firebaseConfigError ?? FirebaseBootstrap.setupHelpMessage;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.appTitle)),
      body: Center(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            maxWidth: 600,
            child: AppCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: (isUnsupported
                            ? AppTheme.warningAmber
                            : theme.colorScheme.primary)
                        .withValues(alpha: 0.14),
                    child: Icon(
                      isUnsupported
                          ? Icons.desktop_access_disabled_outlined
                          : Icons.cloud_off_outlined,
                      size: 30,
                      color: isUnsupported
                          ? AppTheme.warningAmber
                          : theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isUnsupported
                        ? 'Unsupported Desktop Platform'
                        : 'Firebase Configuration Required',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Current platform: ${FirebaseConfig.platformLabel}',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  AppErrorBanner(
                    isWarning: true,
                    message: details,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    isUnsupported
                        ? 'Supported Firebase Targets'
                        : 'How to Configure Firebase',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (isUnsupported) ...[
                    const _SetupStepRow(
                      step: '1',
                      text:
                          'Run Career Assistant on Web (flutter run -d chrome) with --dart-define Firebase options or FlutterFire configuration.',
                    ),
                    const _SetupStepRow(
                      step: '2',
                      text:
                          'Or build/run on Android, iOS, or macOS with FlutterFire configuration generated for your Firebase project.',
                    ),
                  ] else ...[
                    const _SetupStepRow(
                      step: '1',
                      text:
                          'Install CLI tools: npm install -g firebase-tools && dart pub global activate flutterfire_cli',
                    ),
                    const _SetupStepRow(
                      step: '2',
                      text:
                          'Run `flutterfire configure` in the project root to generate lib/firebase_options.dart, android/app/google-services.json, and GoogleService-Info.plist.',
                    ),
                    const _SetupStepRow(
                      step: '3',
                      text:
                          'Enable Email/Password Auth, Cloud Firestore (firebase/firestore.rules), and Storage (firebase/storage.rules) in Firebase Console.',
                    ),
                    const _SetupStepRow(
                      step: '4',
                      text:
                          'For Web without lib/firebase_options.dart, pass --dart-define=FIREBASE_API_KEY=... (see FIREBASE_SETUP.md).',
                    ),
                  ],
                  if (!isUnsupported) ...[
                    const SizedBox(height: 18),
                    AppButton(
                      label: 'Retry Firebase Initialization',
                      icon: Icons.refresh,
                      fullWidth: true,
                      isLoading: authProvider.isLoading,
                      onPressed: authProvider.retryFirebaseInitialization,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SetupStepRow extends StatelessWidget {
  final String step;
  final String text;

  const _SetupStepRow({required this.step, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Text(
              step,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}
