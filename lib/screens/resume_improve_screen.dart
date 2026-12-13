import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/job_match_analysis.dart';
import '../models/parsed_resume.dart';
import '../models/resume_improvement.dart';
import '../services/backend_analyzer_service.dart';
import '../services/backend_client_resolver.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';

/// Phase 6 AI Resume Improvement screen with before-and-after comparison,
/// accept/reject workflow, factual preservation, and saving improved content.
class ResumeImproveScreen extends StatefulWidget {
  final String? initialResumeText;
  final ParsedResumeData? initialParsedResume;
  final BackendAnalyzerService? analyzerService;

  const ResumeImproveScreen({
    super.key,
    this.initialResumeText,
    this.initialParsedResume,
    this.analyzerService,
  });

  @override
  State<ResumeImproveScreen> createState() => _ResumeImproveScreenState();
}

class _ResumeImproveScreenState extends State<ResumeImproveScreen> {
  static const String _generalRole = 'General Technical Role';

  BackendAnalyzerService? _resolvedService;
  BackendAnalyzerService get _service => _resolvedService ??=
      resolveBackendAnalyzerService(context, widget.analyzerService);

  final _resumeController = TextEditingController();
  final _summaryController = TextEditingController();

  String _selectedRole = JobRoleConstants.supportedRoles.first;
  bool _isLoading = false;
  String? _errorMessage;
  ResumeImprovementResult? _result;
  final Map<String, SuggestionDecision> _decisions = {};
  String? _savedOutputPreview;
  bool _hydrated = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialResumeText != null &&
        widget.initialResumeText!.trim().isNotEmpty) {
      _resumeController.text = widget.initialResumeText!.trim();
      _hydrated = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hydrated) {
      final storage = context.read<StorageService?>();
      final improved = storage?.savedImprovedText;
      final latest = storage?.latestAnalysis;
      final text = improved ??
          latest?.parsedResume?.toCombinedAnalysisText() ??
          latest?.extractedText;
      if (text != null && text.trim().isNotEmpty) {
        _resumeController.text = text.trim();
        _hydrated = true;
      }
    }
  }

  @override
  void dispose() {
    _resumeController.dispose();
    _summaryController.dispose();
    super.dispose();
  }

  Future<void> _generateImprovements() async {
    final text = _resumeController.text.trim();
    if (text.length < 20) {
      setState(() {
        _errorMessage =
            'Please provide at least 20 characters of resume text before generating improvements.';
      });
      return;
    }

    final storage = context.read<StorageService?>();
    final parsed = widget.initialParsedResume ??
        storage?.savedImprovedParsed ??
        storage?.latestAnalysis?.parsedResume;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _savedOutputPreview = null;
    });

    try {
      final response = await _service.improveResume(
        resumeText: text,
        targetRole: _selectedRole == _generalRole ? null : _selectedRole,
        professionalSummary: _summaryController.text.trim().isEmpty
            ? null
            : _summaryController.text.trim(),
        parsedResume: parsed,
      );

      if (!mounted) return;
      setState(() {
        _result = response;
        _decisions
          ..clear()
          ..addEntries(
            response.suggestions.map(
              (s) => MapEntry(s.id, SuggestionDecision.pending),
            ),
          );
      });
    } on BackendAnalyzerException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not generate improvements: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _setAll(SuggestionDecision decision) {
    final result = _result;
    if (result == null) return;
    setState(() {
      for (final s in result.suggestions) {
        _decisions[s.id] = decision;
      }
    });
  }

  Future<void> _saveAcceptedImprovements() async {
    final result = _result;
    if (result == null) return;

    final acceptedCount = _decisions.values
        .where((d) => d == SuggestionDecision.accepted)
        .length;
    if (acceptedCount == 0) {
      setState(() {
        _errorMessage =
            'Accept at least one suggestion before saving improved content.';
      });
      return;
    }

    final storage = context.read<StorageService?>();
    final baseParsed = widget.initialParsedResume ??
        storage?.savedImprovedParsed ??
        storage?.latestAnalysis?.parsedResume;

    final applied = result.applyAccepted(
      baseResumeText: _resumeController.text,
      baseParsed: baseParsed,
      decisions: _decisions,
    );

    storage?.saveImprovedResume(
      updatedText: applied.updatedText,
      updatedParsed: applied.updatedParsed,
    );

    setState(() {
      _resumeController.text = applied.updatedText;
      _savedOutputPreview = applied.updatedText;
      _errorMessage = null;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Saved $acceptedCount accepted improvement${acceptedCount == 1 ? '' : 's'} to your active resume.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final roleOptions = [_generalRole, ...JobRoleConstants.supportedRoles];
    final result = _result;

    final acceptedCount = _decisions.values
        .where((d) => d == SuggestionDecision.accepted)
        .length;
    final rejectedCount = _decisions.values
        .where((d) => d == SuggestionDecision.rejected)
        .length;
    final pendingCount = _decisions.values
        .where((d) => d == SuggestionDecision.pending)
        .length;

    return Scaffold(
      appBar: AppBar(title: const Text('AI Resume Improvement')),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.auto_fix_high_outlined,
                            color: theme.colorScheme.primary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Fact-Preserving AI Resume Rewrite',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Improve summaries, project bullets, internship/experience phrasing, '
                      'action verbs, grammar, and role alignment without inventing skills or metrics.',
                      style: theme.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    AppDropdownField<String>(
                      value: _selectedRole,
                      label: 'Target Role Framing',
                      prefixIcon: Icons.badge_outlined,
                      items: roleOptions,
                      itemLabel: (r) => r,
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedRole = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _summaryController,
                      label: 'Current Professional Summary (Optional)',
                      hint: 'Paste your current summary if you want it rewritten...',
                      prefixIcon: Icons.short_text_outlined,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      controller: _resumeController,
                      label: 'Resume Text to Improve',
                      hint:
                          'Pre-filled from your latest uploaded PDF, or paste your resume content...',
                      prefixIcon: Icons.description_outlined,
                      maxLines: 6,
                    ),
                    const SizedBox(height: 16),
                    AppButton(
                      label: 'Generate Improvements',
                      icon: Icons.auto_awesome_outlined,
                      fullWidth: true,
                      isLoading: _isLoading,
                      onPressed: _isLoading ? null : _generateImprovements,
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
                  message:
                      'Generating role-tailored, fact-preserving rewrite suggestions...',
                ),
              ] else if (result != null) ...[
                const SizedBox(height: 20),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Before & After Suggestions (${result.suggestions.length})',
                            style: theme.textTheme.titleLarge,
                          ),
                          Chip(label: Text('$acceptedCount accepted')),
                          Chip(label: Text('$rejectedCount rejected')),
                          Chip(label: Text('$pendingCount pending')),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          AppButton(
                            label: 'Accept All',
                            icon: Icons.done_all,
                            variant: AppButtonVariant.tonal,
                            onPressed: () => _setAll(SuggestionDecision.accepted),
                          ),
                          AppButton(
                            label: 'Reset Decisions',
                            icon: Icons.refresh,
                            variant: AppButtonVariant.outlined,
                            onPressed: () => _setAll(SuggestionDecision.pending),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                for (final suggestion in result.suggestions) ...[
                  _BeforeAfterComparisonCard(
                    suggestion: suggestion,
                    decision:
                        _decisions[suggestion.id] ?? SuggestionDecision.pending,
                    onAccept: () => setState(
                      () => _decisions[suggestion.id] =
                          SuggestionDecision.accepted,
                    ),
                    onReject: () => setState(
                      () => _decisions[suggestion.id] =
                          SuggestionDecision.rejected,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (result.grammarAndReadabilityNotes.isNotEmpty ||
                    result.roleSpecificTips.isNotEmpty) ...[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final twoCols = constraints.maxWidth >= 760;
                      final cards = [
                        if (result.grammarAndReadabilityNotes.isNotEmpty)
                          _NotesCard(
                            title: 'Grammar & Readability Notes',
                            icon: Icons.spellcheck_outlined,
                            items: result.grammarAndReadabilityNotes,
                          ),
                        if (result.roleSpecificTips.isNotEmpty)
                          _NotesCard(
                            title: 'Role-Specific Recommendations',
                            icon: Icons.work_outline,
                            items: result.roleSpecificTips,
                          ),
                      ];
                      if (!twoCols || cards.length == 1) {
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
                  const SizedBox(height: 8),
                ],
                AppButton(
                  label: 'Save Improved Content',
                  icon: Icons.save_outlined,
                  fullWidth: true,
                  onPressed: _saveAcceptedImprovements,
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    '${result.disclaimer} (Provider: ${result.provider} / ${result.model})',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
              if (_savedOutputPreview != null) ...[
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Saved Improved Resume',
                            style: theme.textTheme.titleMedium,
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: _savedOutputPreview!),
                              );
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Copied improved resume text.'),
                                ),
                              );
                            },
                            icon: const Icon(Icons.copy_outlined, size: 18),
                            label: const Text('Copy'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        _savedOutputPreview!,
                        style: theme.textTheme.bodyMedium,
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

class _BeforeAfterComparisonCard extends StatelessWidget {
  final ResumeImprovementSuggestion suggestion;
  final SuggestionDecision decision;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _BeforeAfterComparisonCard({
    required this.suggestion,
    required this.decision,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusBadge = switch (decision) {
      SuggestionDecision.accepted => ('Accepted', AppTheme.successGreen),
      SuggestionDecision.rejected => ('Rejected', AppTheme.errorRed),
      SuggestionDecision.pending => ('Pending Review', AppTheme.warningAmber),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(suggestion.categoryLabel),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  suggestion.title,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusBadge.$2.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusBadge.$1,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: statusBadge.$2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final sideBySide = constraints.maxWidth >= 680;
              final beforeBox = _ComparisonBox(
                label: 'Before (Original)',
                text: suggestion.originalText,
                accent: AppTheme.errorRed,
              );
              final afterBox = _ComparisonBox(
                label: 'After (Improved)',
                text: suggestion.improvedText,
                accent: AppTheme.successGreen,
              );

              if (sideBySide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: beforeBox),
                    const SizedBox(width: 12),
                    Expanded(child: afterBox),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  beforeBox,
                  const SizedBox(height: 10),
                  afterBox,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          Text(
            'Why: ${suggestion.reason}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Factual Check: ${suggestion.factualPreservationNote}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          if (suggestion.actionVerbsSuggested.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: suggestion.actionVerbsSuggested
                  .map(
                    (verb) => Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(verb),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: decision == SuggestionDecision.accepted
                      ? 'Accepted'
                      : 'Accept',
                  icon: Icons.check_circle_outline,
                  variant: decision == SuggestionDecision.accepted
                      ? AppButtonVariant.primary
                      : AppButtonVariant.tonal,
                  onPressed: onAccept,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AppButton(
                  label: decision == SuggestionDecision.rejected
                      ? 'Rejected'
                      : 'Reject',
                  icon: Icons.cancel_outlined,
                  variant: AppButtonVariant.outlined,
                  onPressed: onReject,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ComparisonBox extends StatelessWidget {
  final String label;
  final String text;
  final Color accent;

  const _ComparisonBox({
    required this.label,
    required this.text,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          SelectableText(text, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _NotesCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<String> items;

  const _NotesCard({
    required this.title,
    required this.icon,
    required this.items,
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
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in items) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('• '),
                Expanded(child: Text(item, style: theme.textTheme.bodyMedium)),
              ],
            ),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }
}
