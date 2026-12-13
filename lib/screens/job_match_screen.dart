import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/job_match_analysis.dart';
import '../models/parsed_resume.dart';
import '../services/backend_analyzer_service.dart';
import '../services/backend_client_resolver.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Interactive Job Description Matching and Visual Skill Comparison Dashboard.
class JobMatchDashboard extends StatefulWidget {
  final String? initialResumeText;
  final ParsedResumeData? initialParsedResume;
  final BackendAnalyzerService? analyzerService;
  final VoidCallback? onOpenUpload;

  const JobMatchDashboard({
    super.key,
    this.initialResumeText,
    this.initialParsedResume,
    this.analyzerService,
    this.onOpenUpload,
  });

  @override
  State<JobMatchDashboard> createState() => _JobMatchDashboardState();
}

class _JobMatchDashboardState extends State<JobMatchDashboard> {
  static const String _customJdOnly = 'Custom Job Description Only';

  BackendAnalyzerService? _resolvedService;
  BackendAnalyzerService get _service => _resolvedService ??=
      resolveBackendAnalyzerService(context, widget.analyzerService);

  final _jdController = TextEditingController();
  final _resumeTextController = TextEditingController();

  String _selectedRole = JobRoleConstants.supportedRoles.first;
  bool _isLoading = false;
  String? _errorMessage;
  JobMatchAnalysis? _result;
  bool _syncedLatestResume = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialResumeText != null &&
        widget.initialResumeText!.trim().isNotEmpty) {
      _resumeTextController.text = widget.initialResumeText!.trim();
      _syncedLatestResume = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_syncedLatestResume) {
      final latest = context.read<StorageService?>()?.latestAnalysis;
      if (latest != null) {
        final text = latest.parsedResume?.toCombinedAnalysisText() ??
            latest.extractedText;
        if (text.trim().isNotEmpty) {
          _resumeTextController.text = text.trim();
          _syncedLatestResume = true;
        }
      }
    }
  }

  @override
  void dispose() {
    _jdController.dispose();
    _resumeTextController.dispose();
    super.dispose();
  }

  Future<void> _runMatch() async {
    final latest = context.read<StorageService?>()?.latestAnalysis;
    final parsed = widget.initialParsedResume ?? latest?.parsedResume;
    final resumeText = _resumeTextController.text.trim();
    final jdText = _jdController.text.trim();
    final targetRole = _selectedRole == _customJdOnly ? null : _selectedRole;

    if (resumeText.length < 20) {
      setState(() {
        _errorMessage =
            'Please upload a PDF resume or paste at least 20 characters of resume text first.';
      });
      return;
    }

    if (targetRole == null && jdText.isEmpty) {
      setState(() {
        _errorMessage =
            'Select a target role or paste a job description to compare.';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final match = await _service.matchJob(
        resumeText: resumeText,
        jobDescription: jdText.isEmpty ? null : jdText,
        targetRole: targetRole,
        parsedResume: parsed,
      );
      if (!mounted) return;
      setState(() {
        _result = match;
      });
    } on BackendAnalyzerException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Job matching failed: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final latest = context.watch<StorageService?>()?.latestAnalysis;
    final roleOptions = [_customJdOnly, ...JobRoleConstants.supportedRoles];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.compare_arrows_rounded,
                      color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Job Description & Role Skill-Gap Matcher',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Compare your resume against role expectations and pasted job descriptions. '
                'Skills mentioned without applied project or work evidence receive partial credit only.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              AppDropdownField<String>(
                value: _selectedRole,
                label: 'Target Role',
                prefixIcon: Icons.badge_outlined,
                items: roleOptions,
                itemLabel: (r) => r,
                onChanged: (val) {
                  if (val != null) setState(() => _selectedRole = val);
                },
              ),
              const SizedBox(height: 14),
              AppTextField(
                controller: _jdController,
                label: 'Job Description (Optional when Role is selected)',
                hint:
                    'Paste required skills, responsibilities, and qualifications from a job posting...',
                prefixIcon: Icons.assignment_outlined,
                maxLines: 5,
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      latest != null
                          ? 'Using resume: ${latest.fileName}'
                          : 'Resume Text',
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (widget.onOpenUpload != null)
                    TextButton.icon(
                      onPressed: widget.onOpenUpload,
                      icon: const Icon(Icons.upload_file_outlined, size: 18),
                      label: const Text('Upload PDF'),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              AppTextField(
                controller: _resumeTextController,
                label: 'Resume Text for Matching',
                hint:
                    'Automatically filled from your uploaded PDF, or paste resume text here...',
                prefixIcon: Icons.description_outlined,
                maxLines: 4,
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Analyze Job Compatibility',
                icon: Icons.analytics_outlined,
                fullWidth: true,
                isLoading: _isLoading,
                onPressed: _isLoading ? null : _runMatch,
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
            message: 'Extracting requirements and evaluating skill evidence...',
          ),
        ] else if (_result != null) ...[
          const SizedBox(height: 20),
          _SkillComparisonDashboard(analysis: _result!),
        ],
      ],
    );
  }
}

/// Standalone route wrapper when opening Job Match from ResultScreen.
class JobMatchScreen extends StatelessWidget {
  final String? initialResumeText;
  final ParsedResumeData? initialParsedResume;
  final BackendAnalyzerService? analyzerService;

  const JobMatchScreen({
    super.key,
    this.initialResumeText,
    this.initialParsedResume,
    this.analyzerService,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Job Match & Skill Gap')),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          child: JobMatchDashboard(
            initialResumeText: initialResumeText,
            initialParsedResume: initialParsedResume,
            analyzerService: analyzerService,
          ),
        ),
      ),
    );
  }
}

class _SkillComparisonDashboard extends StatelessWidget {
  final JobMatchAnalysis analysis;

  const _SkillComparisonDashboard({required this.analysis});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = analysis.extractedRequiredSkills.length;
    final matchedCount = analysis.matchingSkills.length;
    final partialCount = analysis.partiallyDemonstratedSkills.length;
    final missingCount = analysis.missingSkills.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Visual Skill Comparison Dashboard',
            style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        _CompatibilityScoreCard(analysis: analysis),
        const SizedBox(height: 12),
        _VisualDistributionBar(
          total: total,
          matchedCount: matchedCount,
          partialCount: partialCount,
          missingCount: missingCount,
        ),
        const SizedBox(height: 12),
        _TransparentScoringCard(explanation: analysis.scoringExplanation),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final threeCols = constraints.maxWidth >= 900;
            final cards = [
              _SkillEvidenceColumn(
                title: 'Matching Skills ($matchedCount)',
                subtitle: 'Applied in projects, work, or certifications (1.0 credit)',
                color: AppTheme.successGreen,
                icon: Icons.check_circle_outline,
                items: analysis.matchingSkills,
                emptyMessage: 'No skills with applied project/work evidence yet.',
              ),
              _SkillEvidenceColumn(
                title: 'Partially Demonstrated ($partialCount)',
                subtitle: 'Mentioned without applied evidence (0.5 credit)',
                color: AppTheme.warningAmber,
                icon: Icons.pending_outlined,
                items: analysis.partiallyDemonstratedSkills,
                emptyMessage: 'No mention-only skills flagged.',
              ),
              _SkillEvidenceColumn(
                title: 'Missing Skills ($missingCount)',
                subtitle: 'Not detected in resume (0.0 credit)',
                color: AppTheme.errorRed,
                icon: Icons.cancel_outlined,
                items: analysis.missingSkills,
                emptyMessage: 'All required skills were detected!',
              ),
            ];

            if (!threeCols) {
              return Column(
                children: [
                  for (final c in cards) ...[
                    c,
                    const SizedBox(height: 12),
                  ],
                ],
              );
            }

            final width = (constraints.maxWidth - 24) / 3;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < cards.length; i++) ...[
                  SizedBox(width: width, child: cards[i]),
                  if (i < cards.length - 1) const SizedBox(width: 12),
                ],
              ],
            );
          },
        ),
        if (analysis.extractedQualifications.isNotEmpty) ...[
          const SizedBox(height: 12),
          _QualificationsCard(items: analysis.extractedQualifications),
        ],
        if (analysis.recommendedSkillsToLearn.isNotEmpty) ...[
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.school_outlined,
                        color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Text('Recommended Skills to Learn',
                        style: theme.textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: analysis.recommendedSkillsToLearn
                      .map((skill) => Chip(label: Text(skill)))
                      .toList(),
                ),
              ],
            ),
          ),
        ],
        if (analysis.recommendedProjects.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Recommended Portfolio Projects',
              style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final twoCols = constraints.maxWidth >= 720;
              if (!twoCols) {
                return Column(
                  children: [
                    for (final project in analysis.recommendedProjects) ...[
                      _ProjectCard(project: project),
                      const SizedBox(height: 12),
                    ],
                  ],
                );
              }
              final width = (constraints.maxWidth - 12) / 2;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: analysis.recommendedProjects
                    .map((p) => SizedBox(width: width, child: _ProjectCard(project: p)))
                    .toList(),
              );
            },
          ),
        ],
      ],
    );
  }
}

class _CompatibilityScoreCard extends StatelessWidget {
  final JobMatchAnalysis analysis;

  const _CompatibilityScoreCard({required this.analysis});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = analysis.compatibilityScore;

    return AppCard(
      child: Row(
        children: [
          Container(
            width: 84,
            height: 84,
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppTheme.primaryBlue, AppTheme.secondaryPurple],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$score%',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Job Match',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  analysis.targetRole?.isNotEmpty == true
                      ? analysis.targetRole!
                      : 'Custom Job Description Match',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '${analysis.extractedRequiredSkills.length} required skills evaluated',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Skills: ${analysis.scoringExplanation.skillsScore}% • '
                  'Qualifications: ${analysis.scoringExplanation.qualificationsScore}%',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VisualDistributionBar extends StatelessWidget {
  final int total;
  final int matchedCount;
  final int partialCount;
  final int missingCount;

  const _VisualDistributionBar({
    required this.total,
    required this.matchedCount,
    required this.partialCount,
    required this.missingCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final safeTotal = total == 0 ? 1 : total;
    final matchedFlex = ((matchedCount / safeTotal) * 100).round();
    final partialFlex = ((partialCount / safeTotal) * 100).round();
    final missingFlex = ((missingCount / safeTotal) * 100).round();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Skill Coverage Overview', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 16,
              child: Row(
                children: [
                  if (matchedFlex > 0)
                    Expanded(
                      flex: matchedFlex,
                      child: Container(color: AppTheme.successGreen),
                    ),
                  if (partialFlex > 0)
                    Expanded(
                      flex: partialFlex,
                      child: Container(color: AppTheme.warningAmber),
                    ),
                  if (missingFlex > 0)
                    Expanded(
                      flex: missingFlex,
                      child: Container(color: AppTheme.errorRed),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _LegendDot(
                color: AppTheme.successGreen,
                label: 'Matching ($matchedCount)',
              ),
              _LegendDot(
                color: AppTheme.warningAmber,
                label: 'Partial ($partialCount)',
              ),
              _LegendDot(
                color: AppTheme.errorRed,
                label: 'Missing ($missingCount)',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _TransparentScoringCard extends StatelessWidget {
  final ScoringExplanation explanation;

  const _TransparentScoringCard({required this.explanation});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.calculate_outlined, color: theme.colorScheme.secondary),
              const SizedBox(width: 8),
              Text('How Your Score Was Calculated',
                  style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            explanation.formula,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          for (final note in explanation.notes) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• '),
                Expanded(child: Text(note, style: theme.textTheme.bodySmall)),
              ],
            ),
            const SizedBox(height: 4),
          ],
        ],
      ),
    );
  }
}

class _SkillEvidenceColumn extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final List<SkillEvidenceItem> items;
  final String emptyMessage;

  const _SkillEvidenceColumn({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.items,
    required this.emptyMessage,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          if (items.isEmpty)
            Text(emptyMessage, style: theme.textTheme.bodySmall)
          else
            for (final item in items) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.25)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.skill,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(item.evidence, style: theme.textTheme.bodySmall),
                    if (item.recommendation != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.recommendation!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}

class _QualificationsCard extends StatelessWidget {
  final List<QualificationCheck> items;

  const _QualificationsCard({required this.items});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Extracted Qualifications Check',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          for (final item in items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  item.status == 'met'
                      ? Icons.check_circle
                      : item.status == 'partial'
                          ? Icons.pending
                          : Icons.cancel_outlined,
                  size: 18,
                  color: item.status == 'met'
                      ? AppTheme.successGreen
                      : item.status == 'partial'
                          ? AppTheme.warningAmber
                          : AppTheme.errorRed,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.requirement,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(item.evidence, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  final RecommendedProject project;

  const _ProjectCard({required this.project});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(project.title, style: theme.textTheme.titleMedium),
              ),
              if (project.estimatedScope.isNotEmpty)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(project.estimatedScope),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(project.description, style: theme.textTheme.bodyMedium),
          if (project.targetSkills.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: project.targetSkills
                  .map((skill) => Chip(label: Text(skill)))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
