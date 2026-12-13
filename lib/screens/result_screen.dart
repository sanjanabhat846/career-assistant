import 'package:flutter/material.dart';
import '../models/ai_resume_analysis.dart';
import '../models/resume_analysis.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';
import 'interview_prep_screen.dart';
import 'job_match_screen.dart';
import 'resume_builder_screen.dart';
import 'resume_improve_screen.dart';

/// Reusable screen displaying AI resume quality, ATS compatibility breakdown,
/// detected skills, and company match results.
class ResultScreen extends StatelessWidget {
  final ResumeAnalysisResult result;
  final VoidCallback? onAnalyzeAnother;

  const ResultScreen({
    super.key,
    required this.result,
    this.onAnalyzeAnother,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topCompany = result.topCompany;
    final ai = result.aiAnalysis;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analysis Results'),
      ),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SummaryHeaderCard(result: result, topCompany: topCompany),
              const SizedBox(height: 16),
              if (result.aiErrorMessage != null) ...[
                AppErrorBanner(
                  isWarning: true,
                  message: 'AI & ATS Analyzer: ${result.aiErrorMessage!}',
                ),
                const SizedBox(height: 16),
              ],
              if (result.extractedText.trim().isEmpty)
                const AppEmptyState(
                  icon: Icons.description_outlined,
                  title: 'No Resume Text Available',
                  description:
                      'Upload a text-based PDF resume to see detected skills, AI feedback, and ATS compatibility.',
                )
              else ...[
                if (ai != null) ...[
                  _AiAndAtsScoreRow(ai: ai),
                  const SizedBox(height: 16),
                  _AtsBreakdownCard(breakdown: ai.atsBreakdown),
                  const SizedBox(height: 16),
                  _SectionFeedbackCard(feedback: ai.sectionFeedback),
                  const SizedBox(height: 16),
                  _AiInsightsGrid(ai: ai),
                  const SizedBox(height: 16),
                  _KeywordsCard(ai: ai),
                  const SizedBox(height: 16),
                ],
                _SkillsSection(result: result),
                const SizedBox(height: 16),
                Text(
                  'Company Compatibility',
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                if (result.companyMatches.isEmpty)
                  const AppEmptyState(
                    icon: Icons.business_outlined,
                    title: 'No Company Profiles Loaded',
                    description: 'Add target companies to compare your skills.',
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 760 ? 2 : 1;
                      if (columns == 1) {
                        return Column(
                          children: [
                            for (final match in result.companyMatches) ...[
                              _CompanyMatchCard(match: match),
                              const SizedBox(height: 12),
                            ],
                          ],
                        );
                      }
                      return Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: result.companyMatches
                            .map(
                              (match) => SizedBox(
                                width: (constraints.maxWidth - 12) / 2,
                                child: _CompanyMatchCard(match: match),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                const SizedBox(height: 16),
                _RecommendationsCard(result: result),
                if (ai != null) ...[
                  const SizedBox(height: 14),
                  AppCard(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      '${ai.disclaimer} (Provider: ${ai.provider} / ${ai.model})',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                AppButton(
                  label: 'Compare with Job Description / Role',
                  icon: Icons.compare_arrows_rounded,
                  variant: AppButtonVariant.tonal,
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => JobMatchScreen(
                          initialResumeText:
                              result.parsedResume?.toCombinedAnalysisText() ??
                                  result.extractedText,
                          initialParsedResume: result.parsedResume,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                AppButton(
                  label: 'Improve Resume with AI',
                  icon: Icons.auto_fix_high_outlined,
                  variant: AppButtonVariant.outlined,
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ResumeImproveScreen(
                          initialResumeText:
                              result.parsedResume?.toCombinedAnalysisText() ??
                                  result.extractedText,
                          initialParsedResume: result.parsedResume,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                AppButton(
                  label: 'Practice Interview Questions',
                  icon: Icons.record_voice_over_outlined,
                  variant: AppButtonVariant.outlined,
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => InterviewPrepScreen(
                          initialResumeText:
                              result.parsedResume?.toCombinedAnalysisText() ??
                                  result.extractedText,
                          initialParsedResume: result.parsedResume,
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                AppButton(
                  label: 'Build Tailored Resume (A4 PDF)',
                  icon: Icons.article_outlined,
                  variant: AppButtonVariant.outlined,
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ResumeBuilderScreen(
                          initialImportedResume: result.parsedResume,
                        ),
                      ),
                    );
                  },
                ),
              ],
              if (onAnalyzeAnother != null) ...[
                const SizedBox(height: 20),
                AppButton(
                  label: 'Analyze Another Resume',
                  icon: Icons.upload_file_outlined,
                  fullWidth: true,
                  onPressed: () {
                    Navigator.of(context).pop();
                    onAnalyzeAnother?.call();
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryHeaderCard extends StatelessWidget {
  final ResumeAnalysisResult result;
  final CompanyMatch? topCompany;

  const _SummaryHeaderCard({
    required this.result,
    required this.topCompany,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final score = result.aiAnalysis?.overallScore ?? result.topMatchPercentage;
    final badgeLabel =
        result.aiAnalysis != null ? 'Overall Score' : 'Top Match';

    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 82,
            height: 82,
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
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    badgeLabel,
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
                  result.fileName,
                  style: theme.textTheme.titleMedium,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  topCompany != null
                      ? 'Best Match: ${topCompany!.companyName} (${topCompany!.matchPercentage}%)'
                      : 'Resume Analysis Complete',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${result.matchedSkills.length} tracked skills detected',
                  style: theme.textTheme.bodySmall,
                ),
                if (result.parsedResume != null &&
                    result.parsedResume!.name.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    [
                      result.parsedResume!.name.trim(),
                      if (result.parsedResume!.email.trim().isNotEmpty)
                        result.parsedResume!.email.trim(),
                    ].join(' • '),
                    style: theme.textTheme.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AiAndAtsScoreRow extends StatelessWidget {
  final AiResumeAnalysis ai;

  const _AiAndAtsScoreRow({required this.ai});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final sideBySide = constraints.maxWidth >= 560;
        final overallCard = _ScoreTileCard(
          title: 'Overall Resume Quality',
          score: ai.overallScore,
          icon: Icons.auto_awesome_outlined,
          color: AppTheme.primaryBlue,
          subtitle: 'Content, clarity, and impact out of 100',
        );
        final atsCard = _ScoreTileCard(
          title: 'ATS Compatibility',
          score: ai.atsScore,
          icon: Icons.fact_check_outlined,
          color: AppTheme.secondaryPurple,
          subtitle: 'Parsing, keywords, and formatting readiness',
        );

        if (sideBySide) {
          return Row(
            children: [
              Expanded(child: overallCard),
              const SizedBox(width: 12),
              Expanded(child: atsCard),
            ],
          );
        }
        return Column(
          children: [
            overallCard,
            const SizedBox(height: 12),
            atsCard,
          ],
        );
      },
    );
  }
}

class _ScoreTileCard extends StatelessWidget {
  final String title;
  final int score;
  final IconData icon;
  final Color color;
  final String subtitle;

  const _ScoreTileCard({
    required this.title,
    required this.score,
    required this.icon,
    required this.color,
    required this.subtitle,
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
              Icon(icon, color: color, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
              Text(
                '$score / 100',
                style: theme.textTheme.titleLarge?.copyWith(color: color),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (score / 100).clamp(0.0, 1.0),
              minHeight: 8,
              color: color,
              backgroundColor: color.withValues(alpha: 0.14),
            ),
          ),
          const SizedBox(height: 8),
          Text(subtitle, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _AtsBreakdownCard extends StatelessWidget {
  final AtsBreakdown breakdown;

  const _AtsBreakdownCard({required this.breakdown});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final metrics = [
      ('Section Completeness', breakdown.sectionCompleteness),
      ('Keyword Relevance', breakdown.keywordRelevance),
      ('Job-Description Alignment', breakdown.jobDescriptionAlignment),
      ('Readability', breakdown.readability),
      ('Formatting Compatibility', breakdown.formattingCompatibility),
      ('Skills Relevance', breakdown.skillsRelevance),
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ATS Compatibility Breakdown', style: theme.textTheme.titleLarge),
          const SizedBox(height: 14),
          for (final (label, score) in metrics) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: theme.textTheme.bodyMedium),
                Text(
                  '$score%',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: (score / 100).clamp(0.0, 1.0),
                minHeight: 6,
                color: score >= 75
                    ? AppTheme.successGreen
                    : score >= 50
                        ? AppTheme.primaryBlue
                        : AppTheme.warningAmber,
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _SectionFeedbackCard extends StatelessWidget {
  final SectionFeedback feedback;

  const _SectionFeedbackCard({required this.feedback});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = [
      ('Education', Icons.school_outlined, feedback.education),
      ('Skills', Icons.code_outlined, feedback.skills),
      ('Experience', Icons.work_outline, feedback.experience),
      ('Projects', Icons.folder_open_outlined, feedback.projects),
      ('Certifications', Icons.workspace_premium_outlined, feedback.certifications),
    ];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Section-by-Section Analysis', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          for (final (title, icon, comment) in items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(comment, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _AiInsightsGrid extends StatelessWidget {
  final AiResumeAnalysis ai;

  const _AiInsightsGrid({required this.ai});

  @override
  Widget build(BuildContext context) {
    final cards = [
      _BulletListCard(
        title: 'Strengths',
        icon: Icons.thumb_up_outlined,
        color: AppTheme.successGreen,
        items: ai.strengths,
        emptyText: 'No specific strengths highlighted.',
      ),
      _BulletListCard(
        title: 'Weaknesses',
        icon: Icons.report_problem_outlined,
        color: AppTheme.warningAmber,
        items: ai.weaknesses,
        emptyText: 'No major weaknesses flagged.',
      ),
      _BulletListCard(
        title: 'Missing Sections',
        icon: Icons.playlist_remove_outlined,
        color: AppTheme.errorRed,
        items: ai.missingSections,
        emptyText: 'All core sections appear present.',
      ),
      _BulletListCard(
        title: 'Grammar & Writing Improvements',
        icon: Icons.spellcheck_outlined,
        color: AppTheme.primaryBlue,
        items: ai.grammarAndWritingSuggestions,
        emptyText: 'No grammar or phrasing issues flagged.',
      ),
      _BulletListCard(
        title: 'Formatting & Readability Issues',
        icon: Icons.format_align_left_outlined,
        color: AppTheme.accentIndigo,
        items: ai.formattingAndReadabilityIssues,
        emptyText: 'No formatting or readability issues flagged.',
      ),
      _BulletListCard(
        title: 'Actionable Improvement Suggestions',
        icon: Icons.tips_and_updates_outlined,
        color: AppTheme.secondaryPurple,
        items: ai.actionableSuggestions,
        emptyText: 'No additional suggestions provided.',
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoCols = constraints.maxWidth >= 760;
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
          children: cards.map((c) => SizedBox(width: width, child: c)).toList(),
        );
      },
    );
  }
}

class _BulletListCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final List<String> items;
  final String emptyText;

  const _BulletListCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.items,
    required this.emptyText,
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
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 10),
          if (items.isEmpty)
            Text(emptyText, style: theme.textTheme.bodySmall)
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: items
                  .map(
                    (entry) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• '),
                          Expanded(
                            child: Text(entry, style: theme.textTheme.bodyMedium),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
        ],
      ),
    );
  }
}

class _KeywordsCard extends StatelessWidget {
  final AiResumeAnalysis ai;

  const _KeywordsCard({required this.ai});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (ai.matchedKeywords.isEmpty && ai.missingKeywords.isEmpty) {
      return const SizedBox.shrink();
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('ATS Keyword Alignment', style: theme.textTheme.titleMedium),
          if (ai.matchedKeywords.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Matched Keywords', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ai.matchedKeywords
                  .map(
                    (kw) => Chip(
                      avatar: const Icon(
                        Icons.check_circle,
                        size: 16,
                        color: AppTheme.successGreen,
                      ),
                      label: Text(kw),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (ai.missingKeywords.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Missing Keywords', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ai.missingKeywords
                  .map((kw) => Chip(label: Text(kw)))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _SkillsSection extends StatelessWidget {
  final ResumeAnalysisResult result;

  const _SkillsSection({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Detected Skills', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          if (result.matchedSkills.isEmpty)
            Text(
              'No tracked technical keywords were found in this PDF. '
              'Consider listing core tools and languages explicitly.',
              style: theme.textTheme.bodySmall,
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: result.matchedSkills
                  .map(
                    (skill) => Chip(
                      avatar: const Icon(
                        Icons.check_circle,
                        size: 16,
                        color: AppTheme.successGreen,
                      ),
                      label: Text(skill.toUpperCase()),
                    ),
                  )
                  .toList(),
            ),
          if (result.missingSkills.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Skills to Consider Adding',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: result.missingSkills
                  .map(
                    (skill) => Chip(
                      label: Text(skill.toUpperCase()),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _CompanyMatchCard extends StatelessWidget {
  final CompanyMatch match;

  const _CompanyMatchCard({required this.match});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fraction = (match.matchPercentage / 100).clamp(0.0, 1.0);
    final barColor = match.matchPercentage >= 67
        ? AppTheme.successGreen
        : match.matchPercentage >= 34
            ? AppTheme.primaryBlue
            : AppTheme.warningAmber;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(match.companyName, style: theme.textTheme.titleMedium),
              Text(
                '${match.matchPercentage}%',
                style: theme.textTheme.titleMedium?.copyWith(color: barColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              color: barColor,
              backgroundColor: barColor.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Matched: ${match.matchedSkills.isEmpty ? "None" : match.matchedSkills.join(", ")}',
            style: theme.textTheme.bodySmall,
          ),
          if (match.missingSkills.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Missing: ${match.missingSkills.join(", ")}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RecommendationsCard extends StatelessWidget {
  final ResumeAnalysisResult result;

  const _RecommendationsCard({required this.result});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topMissing = result.companyMatches
        .expand((m) => m.missingSkills)
        .toSet()
        .toList();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, color: theme.colorScheme.secondary),
              const SizedBox(width: 8),
              Text('Next Steps', style: theme.textTheme.titleMedium),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            topMissing.isEmpty
                ? 'Your resume covers all currently tracked skills across target companies!'
                : 'Strengthening ${topMissing.take(4).join(", ")} in your projects or skills section will raise your match score across target employers.',
            style: theme.textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
