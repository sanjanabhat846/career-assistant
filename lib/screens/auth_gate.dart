import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../repositories/auth_repository.dart';
import '../services/theme_provider.dart';
import '../widgets/app_widgets.dart';
import 'email_verification_screen.dart';
import 'firebase_setup_screen.dart';
import 'login_screen.dart';
import 'main_shell_screen.dart';

/// Routes the user based on persistent Firebase authentication state with smooth
/// transitions honoring reduced-motion preferences.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final duration = context.select<ThemeProvider?, Duration>(
      (t) => t?.transitionDuration ?? const Duration(milliseconds: 180),
    );

    final Widget screen = switch (authProvider.status) {
      AuthStatus.initializing => const Scaffold(
          key: ValueKey('auth_initializing'),
          body: AppLoadingIndicator(
            message: 'Initializing Firebase & restoring your session...',
          ),
        ),
      AuthStatus.unconfigured => const FirebaseSetupScreen(
          key: ValueKey('auth_unconfigured'),
        ),
      AuthStatus.unauthenticated => const LoginScreen(
          key: ValueKey('auth_login'),
        ),
      AuthStatus.emailVerificationRequired => const EmailVerificationScreen(
          key: ValueKey('auth_verify'),
        ),
      AuthStatus.authenticated => const MainShellScreen(
          key: ValueKey('auth_shell'),
        ),
    };

    return AnimatedSwitcher(
      duration: duration,
      child: screen,
    );
  }
}
