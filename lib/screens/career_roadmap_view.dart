import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/career_roadmap.dart';
import '../models/job_match_analysis.dart';
import '../repositories/auth_repository.dart';
import '../services/backend_analyzer_service.dart';
import '../services/backend_client_resolver.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';

/// Personalized career roadmap view with milestone tracking, missing skills,
/// verified learning resources, and practical portfolio projects.
class CareerRoadmapView extends StatefulWidget {
  final BackendAnalyzerService? analyzerService;

  const CareerRoadmapView({
    super.key,
    this.analyzerService,
  });

  @override
  State<CareerRoadmapView> createState() => _CareerRoadmapViewState();
}

class _CareerRoadmapViewState extends State<CareerRoadmapView> {
  BackendAnalyzerService? _resolvedService;
  BackendAnalyzerService get _service => _resolvedService ??=
      resolveBackendAnalyzerService(context, widget.analyzerService);

  String _selectedCareer = JobRoleConstants.supportedRoles.first;
  bool _isLoading = false;
  String? _errorMessage;
  CareerRoadmapResult? _roadmap;
  bool _initializedFromProfile = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initializedFromProfile) {
      _initializedFromProfile = true;
      final profile = context.read<AuthProvider?>()?.profile;
      final storage = context.read<StorageService?>();
      if (profile != null &&
          JobRoleConstants.supportedRoles.contains(profile.targetRole.trim())) {
        _selectedCareer = profile.targetRole.trim();
      } else if (storage?.latestRoadmap != null) {
        _selectedCareer = storage!.latestRoadmap!.targetCareer;
        _roadmap = storage.latestRoadmap;
      }
    }
  }

  Future<void> _generateRoadmap() async {
    final storage = context.read<StorageService?>();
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
      final result = await _service.fetchCareerRoadmap(
        targetCareer: _selectedCareer,
        resumeSkills: resumeSkills,
        resumeText: resumeText,
      );
      if (!mounted) return;
      storage?.saveLatestRoadmap(result);
      setState(() => _roadmap = result);
    } on BackendAnalyzerException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Could not generate career roadmap: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final storage = context.watch<StorageService?>();
    final roadmap = _roadmap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.route_outlined, color: theme.colorScheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Personalized Career Roadmap',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Select a target career to generate ordered learning milestones, '
                'identify missing technical skills, and track your completion progress.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              AppDropdownField<String>(
                value: _selectedCareer,
                label: 'Target Career',
                prefixIcon: Icons.flag_outlined,
                items: JobRoleConstants.supportedRoles,
                itemLabel: (r) => r,
                onChanged: (v) {
                  if (v != null) setState(() => _selectedCareer = v);
                },
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Generate Learning Roadmap',
                icon: Icons.auto_awesome_outlined,
                fullWidth: true,
                isLoading: _isLoading,
                onPressed: _isLoading ? null : _generateRoadmap,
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
            message: 'Building your personalized career roadmap...',
          ),
        ] else if (roadmap == null) ...[
          const SizedBox(height: 16),
          AppEmptyState(
            icon: Icons.map_outlined,
            title: 'No Roadmap Generated Yet',
            description:
                'Choose your target role and tap Generate Learning Roadmap to see milestones, resources, and projects.',
            actionLabel: 'Generate Roadmap',
            onAction: _generateRoadmap,
          ),
        ] else ...[
          const SizedBox(height: 16),
          _RoadmapProgressCard(
            roadmap: roadmap,
            completedCount: storage?.completedCountFor(roadmap) ?? 0,
            progress: storage?.progressFor(roadmap) ?? 0,
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Skill Gap Summary', style: theme.textTheme.titleMedium),
                const SizedBox(height: 10),
                if (roadmap.missingTechnicalSkills.isNotEmpty) ...[
                  Text(
                    'Missing Technical Skills to Learn',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: roadmap.missingTechnicalSkills
                        .map(
                          (skill) => Chip(
                            avatar: const Icon(
                              Icons.school_outlined,
                              size: 16,
                              color: AppTheme.warningAmber,
                            ),
                            label: Text(skill),
                          ),
                        )
                        .toList(),
                  ),
                ],
                if (roadmap.coveredSkills.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Skills Already Covered', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: roadmap.coveredSkills
                        .map(
                          (skill) => Chip(
                            avatar: const Icon(
                              Icons.check_circle,
                              size: 16,
                              color: AppTheme.successGreen,
                            ),
                            label: Text(skill),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Learning Milestones', style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          for (final milestone in roadmap.milestones) ...[
            _MilestoneCard(
              milestone: milestone,
              completed: storage?.isMilestoneCompleted(milestone.id) ?? false,
              onToggle: (value) => storage?.toggleMilestone(
                milestone.id,
                completed: value,
              ),
              onCopyResourceUrl: (url) async {
                await Clipboard.setData(ClipboardData(text: url));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Resource URL copied: $url')),
                );
              },
            ),
            const SizedBox(height: 12),
          ],
          if (roadmap.recommendedProjects.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Practical Projects', style: theme.textTheme.titleLarge),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final twoCols = constraints.maxWidth >= 720;
                if (!twoCols) {
                  return Column(
                    children: [
                      for (final p in roadmap.recommendedProjects) ...[
                        _RoadmapProjectCard(project: p),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                }
                final width = (constraints.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: roadmap.recommendedProjects
                      .map((p) => SizedBox(
                            width: width,
                            child: _RoadmapProjectCard(project: p),
                          ))
                      .toList(),
                );
              },
            ),
          ],
        ],
      ],
    );
  }
}

class _RoadmapProgressCard extends StatelessWidget {
  final CareerRoadmapResult roadmap;
  final int completedCount;
  final double progress;

  const _RoadmapProgressCard({
    required this.roadmap,
    required this.completedCount,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final total = roadmap.milestones.length;
    final pct = (progress * 100).round();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${roadmap.targetCareer} Progress',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text(
                '$pct%',
                style: theme.textTheme.titleLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress.clamp(0.0, 1.0),
              minHeight: 10,
              color: AppTheme.successGreen,
              backgroundColor: AppTheme.successGreen.withValues(alpha: 0.15),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$completedCount of $total milestones completed',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  final RoadmapMilestone milestone;
  final bool completed;
  final ValueChanged<bool?> onToggle;
  final ValueChanged<String> onCopyResourceUrl;

  const _MilestoneCard({
    required this.milestone,
    required this.completed,
    required this.onToggle,
    required this.onCopyResourceUrl,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: completed,
            onChanged: onToggle,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              milestone.title,
              style: theme.textTheme.titleMedium?.copyWith(
                decoration: completed ? TextDecoration.lineThrough : null,
              ),
            ),
            subtitle: Text(
              '${milestone.stage} • ${milestone.estimatedDuration}',
              style: theme.textTheme.bodySmall,
            ),
          ),
          Text(milestone.description, style: theme.textTheme.bodyMedium),
          if (milestone.skillsCovered.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: milestone.skillsCovered
                  .map(
                    (s) => Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(s),
                    ),
                  )
                  .toList(),
            ),
          ],
          if (milestone.resources.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('Learning Resources', style: theme.textTheme.bodySmall),
            const SizedBox(height: 6),
            for (final resource in milestone.resources)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.menu_book_outlined, size: 18),
                title: Text(resource.title),
                subtitle: Text('${resource.provider} • ${resource.url}'),
                trailing: IconButton(
                  tooltip: 'Copy resource URL',
                  icon: const Icon(Icons.copy_outlined, size: 18),
                  onPressed: () => onCopyResourceUrl(resource.url),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _RoadmapProjectCard extends StatelessWidget {
  final dynamic project;

  const _RoadmapProjectCard({required this.project});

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
                child: Text(project.title as String,
                    style: theme.textTheme.titleMedium),
              ),
              if ((project.estimatedScope as String).isNotEmpty)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(project.estimatedScope as String),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(project.description as String, style: theme.textTheme.bodyMedium),
          if ((project.targetSkills as List<String>).isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: (project.targetSkills as List<String>)
                  .map((s) => Chip(label: Text(s)))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
