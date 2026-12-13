import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../repositories/auth_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Authentication screen supporting Email/Password Login, Signup with
/// preserved profile fields, and Forgot Password reset flow.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const List<String> countries = ['India', 'USA', 'UK'];
  static const List<String> degrees = ['10th', 'PUC', 'B.Tech', 'BCA'];

  final _formKey = GlobalKey<FormState>();
  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  String? country;
  String? degree;
  bool _isSignUpMode = false;

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required';
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(v)) return 'Enter a valid email address';
    return null;
  }

  String? _validatePassword(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (v.length < 6) return 'Password must be at least 6 characters';
    return null;
  }

  Future<void> _submit(AuthProvider authProvider) async {
    authProvider.clearMessages();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_isSignUpMode) {
      await authProvider.signUp(
        name: nameController.text,
        email: emailController.text,
        password: passwordController.text,
        phone: phoneController.text,
        country: country ?? '',
        degree: degree ?? '',
      );
    } else {
      await authProvider.signIn(
        email: emailController.text,
        password: passwordController.text,
      );
    }
  }

  Future<void> _showForgotPasswordDialog(AuthProvider authProvider) async {
    final email = await showDialog<String>(
      context: context,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: emailController.text.trim(),
        emailValidator: _validateEmail,
      ),
    );

    if (email != null && mounted) {
      await authProvider.sendPasswordReset(email);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Career Assistant')),
      body: Center(
        child: SingleChildScrollView(
          child: ResponsiveContainer(
            maxWidth: 520,
            child: AppCard(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            gradient: const LinearGradient(
                              colors: [
                                AppTheme.primaryBlue,
                                AppTheme.secondaryPurple,
                              ],
                            ),
                          ),
                          child: const Icon(
                            Icons.workspace_premium_outlined,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _isSignUpMode
                                    ? 'Create Your Account'
                                    : 'Sign In to Career Assistant',
                                style: theme.textTheme.titleLarge,
                              ),
                              Text(
                                _isSignUpMode
                                    ? 'Save your career profile and analyze resumes.'
                                    : 'Access your career dashboard and resume insights.',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('Login'),
                          icon: Icon(Icons.login),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('Sign Up'),
                          icon: Icon(Icons.person_add_outlined),
                        ),
                      ],
                      selected: {_isSignUpMode},
                      onSelectionChanged: authProvider.isLoading
                          ? null
                          : (selection) {
                              authProvider.clearMessages();
                              setState(() => _isSignUpMode = selection.first);
                            },
                    ),
                    const SizedBox(height: 16),
                    if (!authProvider.isFirebaseConfigured) ...[
                      AppErrorBanner(
                        isWarning: true,
                        message: authProvider.firebaseConfigError ??
                            'Firebase is not configured yet. Follow FIREBASE_SETUP.md to enable authentication.',
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (authProvider.errorMessage != null &&
                        authProvider.errorMessage !=
                            authProvider.firebaseConfigError) ...[
                      AppErrorBanner(
                        message: authProvider.errorMessage!,
                        onDismiss: authProvider.clearMessages,
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (authProvider.infoMessage != null) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.successGreen.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                AppTheme.successGreen.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          authProvider.infoMessage!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppTheme.successGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (_isSignUpMode) ...[
                      AppTextField(
                        controller: nameController,
                        label: 'Name',
                        prefixIcon: Icons.person_outline,
                        textInputAction: TextInputAction.next,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Name is required'
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    AppTextField(
                      controller: emailController,
                      label: 'Email',
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: _validateEmail,
                    ),
                    const SizedBox(height: 12),
                    if (_isSignUpMode) ...[
                      AppTextField(
                        controller: phoneController,
                        label: 'Phone',
                        prefixIcon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Phone is required';
                          }
                          if (v.trim().length < 7) {
                            return 'Enter a valid phone number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      AppDropdownField<String>(
                        value: country,
                        label: 'Select Country',
                        prefixIcon: Icons.public_outlined,
                        items: countries,
                        itemLabel: (c) => c,
                        onChanged: (val) => setState(() => country = val),
                        validator: (val) =>
                            val == null ? 'Select Country' : null,
                      ),
                      const SizedBox(height: 12),
                      AppDropdownField<String>(
                        value: degree,
                        label: 'Select Degree',
                        prefixIcon: Icons.school_outlined,
                        items: degrees,
                        itemLabel: (d) => d,
                        onChanged: (val) => setState(() => degree = val),
                        validator: (val) =>
                            val == null ? 'Select Degree' : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    AppTextField(
                      controller: passwordController,
                      label: 'Password',
                      prefixIcon: Icons.lock_outline,
                      obscureText: true,
                      textInputAction: _isSignUpMode
                          ? TextInputAction.next
                          : TextInputAction.done,
                      validator: _validatePassword,
                      onFieldSubmitted: _isSignUpMode
                          ? null
                          : (_) => _submit(authProvider),
                    ),
                    if (_isSignUpMode) ...[
                      const SizedBox(height: 12),
                      AppTextField(
                        controller: confirmPasswordController,
                        label: 'Confirm Password',
                        prefixIcon: Icons.lock_reset_outlined,
                        obscureText: true,
                        textInputAction: TextInputAction.done,
                        validator: (v) {
                          if (v == null || v.isEmpty) {
                            return 'Please confirm your password';
                          }
                          if (v != passwordController.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                        onFieldSubmitted: (_) => _submit(authProvider),
                      ),
                    ] else ...[
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: authProvider.isFirebaseConfigured &&
                                  !authProvider.isLoading
                              ? () => _showForgotPasswordDialog(authProvider)
                              : null,
                          child: const Text('Forgot Password?'),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    AppButton(
                      label: _isSignUpMode ? 'Create Account' : 'Sign In',
                      icon: _isSignUpMode
                          ? Icons.person_add_outlined
                          : Icons.login,
                      fullWidth: true,
                      isLoading: authProvider.isLoading,
                      onPressed: authProvider.isFirebaseConfigured &&
                              !authProvider.isLoading
                          ? () => _submit(authProvider)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  final String initialEmail;
  final String? Function(String?) emailValidator;

  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.emailValidator,
  });

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Reset Password'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enter your registered email address to receive a password reset link.',
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _controller,
                  label: 'Email',
                  prefixIcon: Icons.email_outlined,
                  keyboardType: TextInputType.emailAddress,
                  validator: widget.emailValidator,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop(_controller.text.trim());
            }
          },
          child: const Text('Send Reset Link'),
        ),
      ],
    );
  }
}
