import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/cloud_history.dart';
import '../repositories/cloud_resume_repository.dart';
import '../services/firebase_storage_service.dart';
import '../services/resume_downloader.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Optional callback override for downloading stored PDFs in tests.
typedef StoredPdfDownloadCallback = Future<String> Function(
  String fileName,
  Uint8List bytes,
);

/// Phase 10 screen for Cloud Resume History, Score Comparison, Activity,
/// and Progress Analytics.
class HistoryAnalyticsScreen extends StatefulWidget {
  final StoredPdfDownloadCallback? downloadOverride;

  const HistoryAnalyticsScreen({
    super.key,
    this.downloadOverride,
  });

  @override
  State<HistoryAnalyticsScreen> createState() => _HistoryAnalyticsScreenState();
}

class _HistoryAnalyticsScreenState extends State<HistoryAnalyticsScreen> {
  String? _olderReportId;
  String? _newerReportId;
  String? _localActionError;

  Future<void> _downloadResume(
    CloudResumeRepository repo,
    StoredResumeRecord record,
  ) async {
    setState(() => _localActionError = null);
    try {
      final bytes = await repo.downloadResumePdf(record);
      final location = widget.downloadOverride != null
          ? await widget.downloadOverride!(record.fileName, bytes)
          : await ResumeDownloader.savePdf(
              fileName: record.fileName,
              bytes: bytes,
            );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Downloaded ${record.fileName} to $location')),
      );
    } on CloudStorageException catch (e) {
      if (!mounted) return;
      setState(() => _localActionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _localActionError = 'Download failed: $e');
    }
  }

  Future<void> _confirmDelete(
    CloudResumeRepository repo,
    StoredResumeRecord record,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Resume & Reports'),
        content: Text(
          'Delete "${record.fileName}", its stored PDF, and all linked analysis reports? '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final ok = await repo.deleteResumeAndReports(record);
      if (ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted "${record.fileName}".')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cloudRepo = context.watch<CloudResumeRepository?>();
    final sessionStorage = context.watch<StorageService?>();

    final cloudEnabled = cloudRepo?.isCloudEnabled ?? false;
    final reports = cloudRepo?.reports ?? const <StoredAnalysisReport>[];
    final resumes = cloudRepo?.resumes ?? const <StoredResumeRecord>[];
    final activities = cloudRepo?.activities ?? const <ActivityLogEntry>[];
    final builderVersions = (cloudRepo?.versions.isNotEmpty == true)
        ? cloudRepo!.versions
        : (sessionStorage?.resumeVersions ?? const []);

    // Default score comparison selection: newest vs second newest
    if (reports.length >= 2) {
      _newerReportId ??= reports.first.id;
      _olderReportId ??= reports[1].id;
      if (!reports.any((r) => r.id == _newerReportId)) {
        _newerReportId = reports.first.id;
      }
      if (!reports.any((r) => r.id == _olderReportId)) {
        _olderReportId = reports[1].id;
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('History & Analytics'),
        actions: [
          if (cloudEnabled)
            IconButton(
              tooltip: 'Refresh cloud history',
              onPressed: cloudRepo!.isLoading ? null : cloudRepo.refreshHistory,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!cloudEnabled) ...[
                const AppErrorBanner(
                  isWarning: true,
                  message:
                      'Cloud sync is inactive (Firebase not configured or user not signed in). '
                      'Configure Firebase (FIREBASE_SETUP.md) and sign in to persist resumes, '
                      'reports, and activity in Firebase Storage & Cloud Firestore.',
                ),
                const SizedBox(height: 16),
              ],
              if (_localActionError != null) ...[
                AppErrorBanner(
                  message: _localActionError!,
                  onDismiss: () => setState(() => _localActionError = null),
                ),
                const SizedBox(height: 14),
              ],
              if (cloudRepo?.errorMessage != null) ...[
                AppErrorBanner(
                  message: cloudRepo!.errorMessage!,
                  onRetry: cloudRepo.refreshHistory,
                  onDismiss: cloudRepo.clearError,
                ),
                const SizedBox(height: 14),
              ],
              if (cloudRepo?.isLoading == true && reports.isEmpty && resumes.isEmpty)
                const AppLoadingIndicator(
                  message: 'Loading your cloud resumes and analytics...',
                )
              else ...[
                Text('Progress Analytics', style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                _AnalyticsSummaryGrid(
                  totalResumes: cloudRepo?.totalResumes ?? 0,
                  totalAnalyses: cloudRepo?.totalAnalyses ??
                      (sessionStorage?.analyses.length ?? 0),
                  bestScore: cloudRepo?.bestOverallScore ?? 0,
                  averageAts: cloudRepo?.averageAtsScore ?? 0,
                ),
                const SizedBox(height: 16),
                if (reports.isNotEmpty) ...[
                  _ScoreTrendCard(reports: reports),
                  const SizedBox(height: 16),
                ],
                if (reports.length >= 2) ...[
                  _ScoreComparisonCard(
                    reports: reports,
                    olderId: _olderReportId!,
                    newerId: _newerReportId!,
                    onSelectOlder: (id) {
                      if (id != null) setState(() => _olderReportId = id);
                    },
                    onSelectNewer: (id) {
                      if (id != null) setState(() => _newerReportId = id);
                    },
                  ),
                  const SizedBox(height: 16),
                ],
                Text('Stored Resumes (${resumes.length})',
                    style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                if (resumes.isEmpty)
                  const AppEmptyState(
                    icon: Icons.cloud_upload_outlined,
                    title: 'No Stored Cloud Resumes Yet',
                    description:
                        'Upload and analyze a PDF resume while signed in to store it securely under your account.',
                  )
                else
                  for (final record in resumes) ...[
                    AppCard(
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: theme.colorScheme.primary
                                .withValues(alpha: 0.12),
                            child: Icon(Icons.picture_as_pdf_outlined,
                                color: theme.colorScheme.primary),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(record.fileName,
                                    style: theme.textTheme.titleMedium),
                                Text(
                                  '${record.pageCount} page(s) • '
                                  '${record.skills.length} skills • '
                                  '${(record.sizeBytes / 1024).toStringAsFixed(1)} KB',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Download stored PDF',
                            onPressed: cloudRepo == null
                                ? null
                                : () => _downloadResume(cloudRepo, record),
                            icon: const Icon(Icons.download_outlined),
                          ),
                          IconButton(
                            tooltip: 'Delete resume and reports',
                            onPressed: cloudRepo == null
                                ? null
                                : () => _confirmDelete(cloudRepo, record),
                            icon: Icon(
                              Icons.delete_outline,
                              color: theme.colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 16),
                Text('Previous Analysis Reports (${reports.length})',
                    style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                if (reports.isEmpty)
                  const AppEmptyState(
                    icon: Icons.analytics_outlined,
                    title: 'No Previous Cloud Reports',
                    description:
                        'Completed resume analyses will appear here so you can track score improvements over time.',
                  )
                else
                  for (final report in reports) ...[
                    AppCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(report.fileName,
                                    style: theme.textTheme.titleMedium),
                                const SizedBox(height: 2),
                                Text(
                                  'Top Company: ${report.topCompanyName} (${report.topCompanyScore}%) • '
                                  '${report.matchedSkills.length} skills',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'Overall ${report.overallScore}%',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: AppTheme.primaryBlue,
                                ),
                              ),
                              Text(
                                'ATS ${report.atsScore}%',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: AppTheme.secondaryPurple,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 16),
                Text('Resume Builder Versions (${builderVersions.length})',
                    style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                if (builderVersions.isEmpty)
                  const AppEmptyState(
                    icon: Icons.layers_outlined,
                    title: 'No Saved Resume Versions',
                    description:
                        'Create tailored resume versions in the Resume Builder to manage them here.',
                  )
                else
                  for (final ver in builderVersions) ...[
                    AppCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ver.versionName,
                                    style: theme.textTheme.titleMedium),
                                Text(
                                  '${ver.targetRole} • ${ver.templateId.label} Template',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (cloudEnabled)
                            IconButton(
                              tooltip: 'Delete version',
                              onPressed: () =>
                                  cloudRepo!.deleteBuilderVersion(ver.id),
                              icon: Icon(
                                Icons.delete_outline,
                                color: theme.colorScheme.error,
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 16),
                Text('Recent Activity', style: theme.textTheme.titleLarge),
                const SizedBox(height: 10),
                if (activities.isEmpty)
                  const AppEmptyState(
                    icon: Icons.history_outlined,
                    title: 'No Recent Activity',
                    description:
                        'Uploads, analyses, version saves, and deletions are recorded here.',
                  )
                else
                  AppCard(
                    child: Column(
                      children: [
                        for (final act in activities.take(10))
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              act.action == 'deleted_resume'
                                  ? Icons.delete_outline
                                  : act.action == 'saved_version'
                                      ? Icons.article_outlined
                                      : Icons.cloud_done_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            title: Text(act.title),
                            subtitle: Text(act.subtitle),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalyticsSummaryGrid extends StatelessWidget {
  final int totalResumes;
  final int totalAnalyses;
  final int bestScore;
  final int averageAts;

  const _AnalyticsSummaryGrid({
    required this.totalResumes,
    required this.totalAnalyses,
    required this.bestScore,
    required this.averageAts,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = [
      ('Stored Resumes', '$totalResumes', AppTheme.primaryBlue),
      ('Analyses Saved', '$totalAnalyses', AppTheme.secondaryPurple),
      ('Best Overall', '$bestScore%', AppTheme.successGreen),
      ('Average ATS', '$averageAts%', AppTheme.accentIndigo),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 820
            ? 4
            : constraints.maxWidth >= 520
                ? 2
                : 1;
        const spacing = 12.0;
        final width = (constraints.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: items
              .map(
                (item) => SizedBox(
                  width: width,
                  child: AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.$2,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: item.$3,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(item.$1, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }
}

class _ScoreTrendCard extends StatelessWidget {
  final List<StoredAnalysisReport> reports;

  const _ScoreTrendCard({required this.reports});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chronological = reports.take(6).toList().reversed.toList();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Score Trend (Oldest → Latest)',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          for (final report in chronological) ...[
            Row(
              children: [
                SizedBox(
                  width: 130,
                  child: Text(
                    report.fileName,
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: (report.overallScore / 100).clamp(0.0, 1.0),
                      minHeight: 8,
                      color: AppTheme.primaryBlue,
                      backgroundColor:
                          AppTheme.primaryBlue.withValues(alpha: 0.14),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('${report.overallScore}%',
                    style: theme.textTheme.bodySmall),
              ],
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

class _ScoreComparisonCard extends StatelessWidget {
  final List<StoredAnalysisReport> reports;
  final String olderId;
  final String newerId;
  final ValueChanged<String?> onSelectOlder;
  final ValueChanged<String?> onSelectNewer;

  const _ScoreComparisonCard({
    required this.reports,
    required this.olderId,
    required this.newerId,
    required this.onSelectOlder,
    required this.onSelectNewer,
  });

  String _formatDelta(int delta) {
    if (delta > 0) return '+$delta pts';
    if (delta < 0) return '$delta pts';
    return '0 pts';
  }

  Color _deltaColor(int delta) {
    if (delta > 0) return AppTheme.successGreen;
    if (delta < 0) return AppTheme.errorRed;
    return AppTheme.warningAmber;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final older = reports.firstWhere((r) => r.id == olderId);
    final newer = reports.firstWhere((r) => r.id == newerId);
    final comparison =
        ScoreComparisonResult.compare(older: older, newer: newer);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Compare Old vs New Resume Scores',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 560;
              final olderField = AppDropdownField<String>(
                value: olderId,
                label: 'Older Report',
                items: reports.map((r) => r.id).toList(),
                itemLabel: (id) {
                  final r = reports.firstWhere((e) => e.id == id);
                  return '${r.fileName} (${r.overallScore}%)';
                },
                onChanged: onSelectOlder,
              );
              final newerField = AppDropdownField<String>(
                value: newerId,
                label: 'Newer Report',
                items: reports.map((r) => r.id).toList(),
                itemLabel: (id) {
                  final r = reports.firstWhere((e) => e.id == id);
                  return '${r.fileName} (${r.overallScore}%)';
                },
                onChanged: onSelectNewer,
              );
              if (wide) {
                return Row(
                  children: [
                    Expanded(child: olderField),
                    const SizedBox(width: 12),
                    Expanded(child: newerField),
                  ],
                );
              }
              return Column(
                children: [
                  olderField,
                  const SizedBox(height: 12),
                  newerField,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              _DeltaBadge(
                label: 'Overall Score',
                detail: '${older.overallScore}% → ${newer.overallScore}%',
                deltaText: _formatDelta(comparison.overallDelta),
                color: _deltaColor(comparison.overallDelta),
              ),
              _DeltaBadge(
                label: 'ATS Score',
                detail: '${older.atsScore}% → ${newer.atsScore}%',
                deltaText: _formatDelta(comparison.atsDelta),
                color: _deltaColor(comparison.atsDelta),
              ),
              _DeltaBadge(
                label: 'Company Match',
                detail:
                    '${older.topCompanyScore}% → ${newer.topCompanyScore}%',
                deltaText: _formatDelta(comparison.companyDelta),
                color: _deltaColor(comparison.companyDelta),
              ),
            ],
          ),
          if (comparison.newSkillsGained.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              'Newly Added Skills: ${comparison.newSkillsGained.join(', ')}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppTheme.successGreen,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DeltaBadge extends StatelessWidget {
  final String label;
  final String detail;
  final String deltaText;
  final Color color;

  const _DeltaBadge({
    required this.label,
    required this.detail,
    required this.deltaText,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: 2),
          Text(
            '$detail ($deltaText)',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
