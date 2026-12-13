import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/company_data.dart';
import '../l10n/app_localizations.dart';
import '../repositories/auth_repository.dart';
import '../repositories/cloud_resume_repository.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';
import 'career_screen.dart';
import 'history_analytics_screen.dart';
import 'interview_prep_screen.dart';
import 'result_screen.dart';
import 'resume_builder_screen.dart';
import 'resume_improve_screen.dart';

/// Main dashboard screen summarizing profile readiness, analyses, and targets.
class HomeScreen extends StatelessWidget {
  final ValueChanged<int>? onNavigateTab;

  const HomeScreen({super.key, this.onNavigateTab});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final authProvider = context.watch<AuthProvider?>();
    final storage = context.watch<StorageService?>();
    final cloudRepo = context.watch<CloudResumeRepository?>();

    final profile = authProvider?.profile;
    final displayName =
        (profile?.name.trim().isNotEmpty == true) ? profile!.name.trim() : 'Career Explorer';
    final analyses = storage?.analyses ?? const [];
    final latest = storage?.latestAnalysis;
    final profileCompletion =
        profile == null ? 0 : (profile.completionRatio * 100).round();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.appTitle),
        actions: [
          if (onNavigateTab != null)
            IconButton(
              tooltip: l10n.navProfile,
              onPressed: () => onNavigateTab!(3),
              icon: const Icon(Icons.person_outline),
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _HeroBanner(
                greetingPrefix: l10n.welcomeBack,
                name: displayName,
                subtitle: profile?.degree.isNotEmpty == true
                    ? '${profile!.degree} • ${profile.country}'
                    : 'Build your career readiness and match skills with top companies.',
                analyzeLabel: l10n.analyzeResume,
                improveLabel: l10n.aiResumeImprove,
                onAnalyzeTap: () => onNavigateTab?.call(1),
                onImproveTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const ResumeImproveScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 900
                      ? 4
                      : constraints.maxWidth >= 560
                          ? 2
                          : 1;
                  final stats = [
                    _StatItem(
                      label: 'Analyses Run',
                      value: '${analyses.length}',
                      icon: Icons.description_outlined,
                      color: AppTheme.primaryBlue,
                    ),
                    _StatItem(
                      label: 'Top Match',
                      value: latest == null ? '--' : '${latest.topMatchPercentage}%',
                      icon: Icons.trending_up_rounded,
                      color: AppTheme.secondaryPurple,
                    ),
                    _StatItem(
                      label: 'Skills Found',
                      value: latest == null ? '0' : '${latest.matchedSkills.length}',
                      icon: Icons.verified_outlined,
                      color: AppTheme.successGreen,
                    ),
                    _StatItem(
                      label: 'Milestones Done',
                      value: '${storage?.totalCompletedMilestones ?? 0}',
                      icon: Icons.route_outlined,
                      color: AppTheme.accentIndigo,
                    ),
                  ];

                  final spacing = 12.0;
                  final itemWidth =
                      (constraints.maxWidth - spacing * (cols - 1)) / cols;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: stats
                        .map(
                          (item) => SizedBox(
                            width: itemWidth,
                            child: _StatCard(item: item),
                          ),
                        )
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.recentAnalyses,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () => onNavigateTab?.call(1),
                    child: const Text('New Analysis'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (analyses.isEmpty)
                AppEmptyState(
                  icon: Icons.analytics_outlined,
                  title: 'No Resume Analyses Yet',
                  description:
                      'Upload your PDF resume to extract skills and measure your match against target companies.',
                  actionLabel: 'Upload Resume',
                  onAction: () => onNavigateTab?.call(1),
                )
              else
                Column(
                  children: analyses.take(3).map((analysis) {
                    final top = analysis.topCompany;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ResultScreen(result: analysis),
                            ),
                          );
                        },
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: theme.colorScheme.primary
                                  .withValues(alpha: 0.12),
                              child: Icon(
                                Icons.picture_as_pdf_outlined,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    analysis.fileName,
                                    style: theme.textTheme.titleMedium,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${analysis.matchedSkills.length} skills • Top: ${top?.companyName ?? "N/A"} (${analysis.topMatchPercentage}%)',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 24),
              Text('Career Growth Tools', style: theme.textTheme.titleLarge),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final twoCols = constraints.maxWidth >= 680;
                  final cards = [
                    AppCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CareerScreen(
                              initialSectionIndex: 1,
                            ),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppTheme.primaryBlue.withValues(alpha: 0.12),
                            child: const Icon(
                              Icons.work_history_outlined,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Job Recommendations',
                                    style: theme.textTheme.titleMedium),
                                Text(
                                  'Filter roles by skills, location, and experience.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                    AppCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const CareerScreen(
                              initialSectionIndex: 2,
                            ),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppTheme.secondaryPurple.withValues(alpha: 0.12),
                            child: const Icon(
                              Icons.route_outlined,
                              color: AppTheme.secondaryPurple,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Career Roadmap ($profileCompletion% profile)',
                                    style: theme.textTheme.titleMedium),
                                Text(
                                  storage?.latestRoadmap != null
                                      ? '${storage!.completedCountFor(storage.latestRoadmap!)} of ${storage.latestRoadmap!.milestones.length} milestones done'
                                      : 'Generate learning milestones and track progress.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                    AppCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const InterviewPrepScreen(),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppTheme.successGreen.withValues(alpha: 0.12),
                            child: const Icon(
                              Icons.record_voice_over_outlined,
                              color: AppTheme.successGreen,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('AI Interview Prep',
                                    style: theme.textTheme.titleMedium),
                                Text(
                                  storage != null &&
                                          storage.interviewHistory.isNotEmpty
                                      ? '${storage.interviewHistory.length} answers • Avg ${storage.averageInterviewScore}%'
                                      : 'Technical, project, HR & mock interview practice.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                    AppCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ResumeBuilderScreen(),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppTheme.accentIndigo.withValues(alpha: 0.12),
                            child: const Icon(
                              Icons.article_outlined,
                              color: AppTheme.accentIndigo,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Resume Builder (A4 PDF)',
                                    style: theme.textTheme.titleMedium),
                                Text(
                                  storage != null &&
                                          storage.resumeVersions.isNotEmpty
                                      ? '${storage.resumeVersions.length} saved version(s)'
                                      : 'Create role-specific resumes and export A4 PDFs.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                    AppCard(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const HistoryAnalyticsScreen(),
                          ),
                        );
                      },
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor:
                                AppTheme.primaryBlue.withValues(alpha: 0.12),
                            child: const Icon(
                              Icons.cloud_done_outlined,
                              color: AppTheme.primaryBlue,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('History & Analytics',
                                    style: theme.textTheme.titleMedium),
                                Text(
                                  cloudRepo != null && cloudRepo.totalAnalyses > 0
                                      ? '${cloudRepo.totalResumes} resumes • Best ${cloudRepo.bestOverallScore}%'
                                      : 'Compare scores, manage cloud resumes & activity.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ];

                  if (!twoCols) {
                    return Column(
                      children: [
                        for (final c in cards) ...[
                          c,
                          const SizedBox(height: 12),
                        ],
                      ],
                    );
                  }
                  final width = (constraints.maxWidth - 12) / 2;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: cards
                        .map((c) => SizedBox(width: width, child: c))
                        .toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.targetCompanies,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: () => onNavigateTab?.call(2),
                    child: const Text('Explore All'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 760 ? 3 : 1;
                  final spacing = 12.0;
                  final width =
                      (constraints.maxWidth - spacing * (cols - 1)) / cols;
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: CompanyData.companies.map((company) {
                      final name = company['name'] as String;
                      final skills = List<String>.from(company['skills'] as List);
                      return SizedBox(
                        width: width,
                        child: AppCard(
                          onTap: () => onNavigateTab?.call(2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name, style: theme.textTheme.titleMedium),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: skills
                                    .map((s) => Chip(label: Text(s)))
                                    .toList(),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroBanner extends StatelessWidget {
  final String greetingPrefix;
  final String name;
  final String subtitle;
  final String analyzeLabel;
  final String improveLabel;
  final VoidCallback onAnalyzeTap;
  final VoidCallback onImproveTap;

  const _HeroBanner({
    required this.greetingPrefix,
    required this.name,
    required this.subtitle,
    required this.analyzeLabel,
    required this.improveLabel,
    required this.onAnalyzeTap,
    required this.onImproveTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [AppTheme.primaryBlue, AppTheme.secondaryPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$greetingPrefix, $name',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              ElevatedButton.icon(
                onPressed: onAnalyzeTap,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.primaryBlue,
                ),
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(analyzeLabel),
              ),
              OutlinedButton.icon(
                onPressed: onImproveTap,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.7)),
                ),
                icon: const Icon(Icons.auto_fix_high_outlined),
                label: Text(improveLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatItem {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatItem({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
}

class _StatCard extends StatelessWidget {
  final _StatItem item;

  const _StatCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: item.color.withValues(alpha: 0.14),
            child: Icon(item.icon, color: item.color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.value, style: theme.textTheme.titleLarge),
                Text(
                  item.label,
                  style: theme.textTheme.bodySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
