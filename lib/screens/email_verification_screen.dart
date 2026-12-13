import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../repositories/auth_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Gate screen shown when a signed-in user has not yet verified their email.
class EmailVerificationScreen extends StatelessWidget {
  const EmailVerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authProvider = context.watch<AuthProvider>();
    final email = authProvider.authUser?.email ?? 'your email address';

    return Scaffold(
      appBar: AppBar(title: const Text('Verify Your Email')),
      body: Center(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            maxWidth: 520,
            child: AppCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor:
                        theme.colorScheme.primary.withValues(alpha: 0.12),
                    child: Icon(
                      Icons.mark_email_unread_outlined,
                      size: 32,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Confirm Your Email Address',
                    style: theme.textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'We sent a verification link to $email. '
                    'Open the link in your inbox (also check Spam/Promotions), then tap Continue below.',
                    style: theme.textTheme.bodyMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  if (authProvider.errorMessage != null) ...[
                    AppErrorBanner(
                      message: authProvider.errorMessage!,
                      onDismiss: authProvider.clearMessages,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (authProvider.infoMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.primaryBlue.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Text(
                        authProvider.infoMessage!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  AppButton(
                    label: "I've Verified — Continue",
                    icon: Icons.check_circle_outline,
                    fullWidth: true,
                    isLoading: authProvider.isLoading,
                    onPressed: authProvider.refreshVerificationStatus,
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    label: authProvider.resendCooldownSeconds > 0
                        ? 'Resend Cooldown Active — Wait a Moment'
                        : 'Resend Verification Email',
                    icon: Icons.send_outlined,
                    variant: AppButtonVariant.tonal,
                    fullWidth: true,
                    onPressed: authProvider.isLoading ||
                            authProvider.resendCooldownSeconds > 0
                        ? null
                        : authProvider.resendVerificationEmail,
                  ),
                  const SizedBox(height: 10),
                  AppButton(
                    label: 'Sign Out',
                    icon: Icons.logout,
                    variant: AppButtonVariant.outlined,
                    fullWidth: true,
                    onPressed:
                        authProvider.isLoading ? null : authProvider.signOut,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
