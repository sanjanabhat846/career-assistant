import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../l10n/app_localizations.dart';
import '../models/user_profile.dart';
import '../repositories/auth_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// User profile management screen backed by Cloud Firestore via [AuthProvider].
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const List<String> _countries = ['India', 'USA', 'UK'];
  static const List<String> _degrees = ['10th', 'PUC', 'B.Tech', 'BCA'];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _headlineController = TextEditingController();
  final _targetRoleController = TextEditingController();

  String? _country;
  String? _degree;
  String? _hydratedUid;
  String? _successMessage;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _headlineController.dispose();
    _targetRoleController.dispose();
    super.dispose();
  }

  void _syncFromProfile(UserProfile profile) {
    if (_hydratedUid == profile.uid &&
        _nameController.text.isNotEmpty) {
      return;
    }
    _hydratedUid = profile.uid;
    _nameController.text = profile.name;
    _phoneController.text = profile.phone;
    _headlineController.text = profile.headline;
    _targetRoleController.text = profile.targetRole;
    _country =
        _countries.contains(profile.country) ? profile.country : null;
    _degree = _degrees.contains(profile.degree) ? profile.degree : null;
  }

  Future<void> _save(AuthProvider authProvider, UserProfile current) async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final updated = current.copyWith(
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      country: _country ?? '',
      degree: _degree ?? '',
      headline: _headlineController.text.trim(),
      targetRole: _targetRoleController.text.trim(),
    );

    final ok = await authProvider.updateProfile(updated);
    if (!mounted) return;
    if (ok) {
      final l10n = AppLocalizations.of(context);
      setState(() => _successMessage = l10n.profileUpdated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.profileUpdated)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider>();
    final profile = authProvider.profile;

    if (profile != null) {
      _syncFromProfile(profile);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.profileTitle),
        actions: [
          IconButton(
            tooltip: 'Refresh profile',
            onPressed: authProvider.isProfileLoading
                ? null
                : authProvider.retryProfileLoad,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Builder(
        builder: (context) {
          if (authProvider.isProfileLoading && profile == null) {
            return const AppLoadingIndicator(
              message: 'Loading your profile from Cloud Firestore...',
            );
          }

          if (profile == null) {
            return SingleChildScrollView(
              child: ResponsiveContainer(
                maxWidth: 720,
                child: AppEmptyState(
                  icon: Icons.person_off_outlined,
                  title: 'Profile Unavailable',
                  description: authProvider.errorMessage ??
                      'We could not load your profile details.',
                  actionLabel: 'Retry',
                  onAction: authProvider.retryProfileLoad,
                ),
              ),
            );
          }

          final verified = authProvider.authUser?.emailVerified ??
              profile.emailVerified;

          return SingleChildScrollView(
            child: ResponsiveContainer(
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (authProvider.errorMessage != null) ...[
                    AppErrorBanner(
                      message: authProvider.errorMessage!,
                      onRetry: authProvider.retryProfileLoad,
                      onDismiss: authProvider.clearMessages,
                    ),
                    const SizedBox(height: 14),
                  ],
                  if (_successMessage != null) ...[
                    AppSuccessBanner(
                      message: _successMessage!,
                      onDismiss: () => setState(() => _successMessage = null),
                    ),
                    const SizedBox(height: 14),
                  ],
                  AppCard(
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: theme.colorScheme.primary
                              .withValues(alpha: 0.14),
                          child: Text(
                            profile.name.trim().isNotEmpty
                                ? profile.name.trim()[0].toUpperCase()
                                : '?',
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.name.isEmpty
                                    ? 'Complete Your Profile'
                                    : profile.name,
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                profile.email,
                                style: theme.textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              Chip(
                                visualDensity: VisualDensity.compact,
                                avatar: Icon(
                                  verified
                                      ? Icons.verified
                                      : Icons.mark_email_unread_outlined,
                                  size: 16,
                                  color: verified
                                      ? AppTheme.successGreen
                                      : AppTheme.warningAmber,
                                ),
                                label: Text(
                                  verified
                                      ? 'Email Verified'
                                      : 'Email Unverified',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AppCard(
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.personalDetails,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 16),
                          AppTextField(
                            controller: _nameController,
                            label: 'Full Name',
                            prefixIcon: Icons.person_outline,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Name is required'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            controller: _phoneController,
                            label: 'Phone',
                            prefixIcon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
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
                          const SizedBox(height: 14),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final sideBySide = constraints.maxWidth >= 520;
                              final countryField = AppDropdownField<String>(
                                value: _country,
                                label: 'Country',
                                prefixIcon: Icons.public_outlined,
                                items: _countries,
                                itemLabel: (c) => c,
                                onChanged: (v) => setState(() => _country = v),
                                validator: (v) =>
                                    v == null ? 'Select a country' : null,
                              );
                              final degreeField = AppDropdownField<String>(
                                value: _degree,
                                label: 'Degree',
                                prefixIcon: Icons.school_outlined,
                                items: _degrees,
                                itemLabel: (d) => d,
                                onChanged: (v) => setState(() => _degree = v),
                                validator: (v) =>
                                    v == null ? 'Select a degree' : null,
                              );

                              if (sideBySide) {
                                return Row(
                                  children: [
                                    Expanded(child: countryField),
                                    const SizedBox(width: 12),
                                    Expanded(child: degreeField),
                                  ],
                                );
                              }
                              return Column(
                                children: [
                                  countryField,
                                  const SizedBox(height: 14),
                                  degreeField,
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            controller: _targetRoleController,
                            label: 'Target Role (Optional)',
                            hint: 'e.g. Flutter Developer, Backend Engineer',
                            prefixIcon: Icons.work_outline,
                          ),
                          const SizedBox(height: 14),
                          AppTextField(
                            controller: _headlineController,
                            label: 'Career Headline (Optional)',
                            hint: 'Short summary of your career goal',
                            prefixIcon: Icons.badge_outlined,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 20),
                          AppButton(
                            label: l10n.saveProfile,
                            icon: Icons.save_outlined,
                            fullWidth: true,
                            isLoading: authProvider.isLoading,
                            onPressed: () => _save(authProvider, profile),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
