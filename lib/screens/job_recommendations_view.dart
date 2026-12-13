import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/job_match_analysis.dart';
import '../models/job_recommendation.dart';
import '../repositories/auth_repository.dart';
import '../services/backend_analyzer_service.dart';
import '../services/backend_client_resolver.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';

/// Responsive job recommendations view with role/location/experience filters
/// and clear distinction between live job API data and sample career portals.
class JobRecommendationsView extends StatefulWidget {
  final BackendAnalyzerService? analyzerService;
  final Future<void> Function(String url)? onOpenLink;

  const JobRecommendationsView({
    super.key,
    this.analyzerService,
    this.onOpenLink,
  });

  @override
  State<JobRecommendationsView> createState() => _JobRecommendationsViewState();
}

class _JobRecommendationsViewState extends State<JobRecommendationsView> {
  static const List<String> _locations = [
    'All Locations',
    'India',
    'USA',
    'UK',
    'Remote',
  ];

  static const List<({String value, String label})> _experienceOptions = [
    (value: 'all', label: 'All Experience'),
    (value: 'entry', label: 'Entry Level (0-2 yrs)'),
    (value: 'mid', label: 'Mid Level (1-3 yrs)'),
    (value: 'senior', label: 'Senior (3+ yrs)'),
  ];

  BackendAnalyzerService? _resolvedService;
  BackendAnalyzerService get _service => _resolvedService ??=
      resolveBackendAnalyzerService(context, widget.analyzerService);

  String _selectedRole = 'All Roles';
  String _selectedLocation = 'All Locations';
  String _selectedExperience = 'all';
  bool _isLoading = false;
  String? _errorMessage;
  JobRecommendationsResult? _result;
  bool _initializedFromProfile = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedFromProfile) {
      _initializedFromProfile = true;
      final profile = context.read<AuthProvider?>()?.profile;
      if (profile != null) {
        if (profile.targetRole.trim().isNotEmpty &&
            JobRoleConstants.supportedRoles.contains(profile.targetRole.trim())) {
          _selectedRole = profile.targetRole.trim();
        }
        if (_locations.contains(profile.country.trim())) {
          _selectedLocation = profile.country.trim();
        }
      }
    }
  }

  Future<void> _fetchRecommendations() async {
    final storage = context.read<StorageService?>();
    final profile = context.read<AuthProvider?>()?.profile;
    final latest = storage?.latestAnalysis;

    final resumeSkills = <String>{
      ...?latest?.matchedSkills,
      ...?latest?.parsedResume?.skills,
    }.toList();

    final resumeText = storage?.savedImprovedText ??
        latest?.parsedResume?.toCombinedAnalysisText() ??
        latest?.extractedText;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await _service.fetchJobRecommendations(
        resumeSkills: resumeSkills,
        resumeText: resumeText,
        role: _selectedRole == 'All Roles' ? null : _selectedRole,
        location: _selectedLocation == 'All Locations' ? null : _selectedLocation,
        experienceLevel: _selectedExperience,
        preferredCountry: profile?.country,
      );
      if (!mounted) return;
      storage?.saveJobRecommendations(result.jobs);
      setState(() => _result = result);
    } on BackendAnalyzerException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not load job recommendations: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleOpenLink(String url) async {
    if (widget.onOpenLink != null) {
      await widget.onOpenLink!(url);
      return;
    }
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Application URL copied: $url')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roleItems = ['All Roles', ...JobRoleConstants.supportedRoles];
    final result = _result;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.work_history_outlined,
                      color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Job Recommendations',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Filter recommendations by role, location, and experience level. '
                'Compatibility is scored against your extracted resume skills.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 720;
                  final roleField = AppDropdownField<String>(
                    value: _selectedRole,
                    label: 'Role',
                    prefixIcon: Icons.badge_outlined,
                    items: roleItems,
                    itemLabel: (r) => r,
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedRole = v);
                    },
                  );
                  final locationField = AppDropdownField<String>(
                    value: _selectedLocation,
                    label: 'Location',
                    prefixIcon: Icons.location_on_outlined,
                    items: _locations,
                    itemLabel: (l) => l,
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedLocation = v);
                    },
                  );
                  final expField = AppDropdownField<String>(
                    value: _selectedExperience,
                    label: 'Experience',
                    prefixIcon: Icons.timeline_outlined,
                    items: _experienceOptions.map((e) => e.value).toList(),
                    itemLabel: (val) => _experienceOptions
                        .firstWhere((e) => e.value == val)
                        .label,
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedExperience = v);
                    },
                  );

                  if (wide) {
                    return Row(
                      children: [
                        Expanded(child: roleField),
                        const SizedBox(width: 12),
                        Expanded(child: locationField),
                        const SizedBox(width: 12),
                        Expanded(child: expField),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      roleField,
                      const SizedBox(height: 12),
                      locationField,
                      const SizedBox(height: 12),
                      expField,
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Find Recommended Jobs',
                icon: Icons.search,
                fullWidth: true,
                isLoading: _isLoading,
                onPressed: _isLoading ? null : _fetchRecommendations,
              ),
            ],
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 14),
          AppErrorBanner(
            message: _errorMessage!,
            onDismiss: () => setState(() => _errorMessage = null),
          ),
        ],
        if (_isLoading) ...[
          const SizedBox(height: 16),
          const AppLoadingIndicator(
            message: 'Matching jobs with your resume skills and filters...',
          ),
        ] else if (result == null) ...[
          const SizedBox(height: 16),
          AppEmptyState(
            icon: Icons.work_outline,
            title: 'Discover Matching Roles',
            description:
                'Tap Find Recommended Jobs to view compatibility percentages and genuine application portals.',
            actionLabel: 'Find Recommended Jobs',
            onAction: _fetchRecommendations,
          ),
        ] else ...[
          const SizedBox(height: 16),
          if (result.usingSampleData) ...[
            AppErrorBanner(
              isWarning: true,
              message: result.dataNotice,
            ),
            const SizedBox(height: 14),
          ],
          if (result.jobs.isEmpty)
            const AppEmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: 'No Jobs Matched Those Filters',
              description:
                  'Try broadening your location, role, or experience filter.',
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 780;
                if (!twoCols) {
                  return Column(
                    children: [
                      for (final job in result.jobs) ...[
                        _JobListingCard(
                          job: job,
                          onOpenUrl: () => _handleOpenLink(job.applyUrl),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                }
                final width = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: result.jobs
                      .map(
                        (job) => SizedBox(
                          width: width,
                          child: _JobListingCard(
                            job: job,
                            onOpenUrl: () => _handleOpenLink(job.applyUrl),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
        ],
      ],
    );
  }
}

class _JobListingCard extends StatelessWidget {
  final JobListingItem job;
  final VoidCallback onOpenUrl;

  const _JobListingCard({
    required this.job,
    required this.onOpenUrl,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matchColor = job.compatibilityPercentage >= 70
        ? AppTheme.successGreen
        : job.compatibilityPercentage >= 40
            ? AppTheme.primaryBlue
            : AppTheme.warningAmber;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(job.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      job.company,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: matchColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${job.compatibilityPercentage}% Match',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: matchColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on_outlined, size: 16),
                  const SizedBox(width: 4),
                  Text(job.location, style: theme.textTheme.bodySmall),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.timeline_outlined, size: 16),
                  const SizedBox(width: 4),
                  Text(job.experienceLevel, style: theme.textTheme.bodySmall),
                ],
              ),
              if (job.isSample)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('Sample Listing'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Required Skills', style: theme.textTheme.bodySmall),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: job.requiredSkills.map((skill) {
              final has = job.matchedSkills.contains(skill);
              return Chip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  has ? Icons.check_circle : Icons.radio_button_unchecked,
                  size: 14,
                  color: has ? AppTheme.successGreen : theme.hintColor,
                ),
                label: Text(skill),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Text(
            job.applyUrl,
            style: theme.textTheme.bodySmall,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 10),
          AppButton(
            label: job.applyLinkLabel,
            icon: Icons.open_in_new,
            variant: AppButtonVariant.tonal,
            fullWidth: true,
            onPressed: onOpenUrl,
          ),
        ],
      ),
    );
  }
}
