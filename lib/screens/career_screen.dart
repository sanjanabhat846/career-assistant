import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/company_data.dart';
import '../services/backend_analyzer_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/responsive_layout.dart';
import 'career_roadmap_view.dart';
import 'job_match_screen.dart';
import 'job_recommendations_view.dart';

/// Career hub combining JD & Skill-Gap Matching, Job Recommendations,
/// Personalized Career Roadmap, and Target Companies.
class CareerScreen extends StatefulWidget {
  final ValueChanged<int>? onNavigateTab;
  final BackendAnalyzerService? analyzerService;
  final int initialSectionIndex;

  const CareerScreen({
    super.key,
    this.onNavigateTab,
    this.analyzerService,
    this.initialSectionIndex = 0,
  });

  @override
  State<CareerScreen> createState() => _CareerScreenState();
}

class _CareerScreenState extends State<CareerScreen> {
  late int _sectionIndex = widget.initialSectionIndex;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final latest = context.watch<StorageService?>()?.latestAnalysis;
    final foundSkills = latest?.matchedSkills ?? const <String>[];

    final filtered = CompanyData.companies.where((company) {
      if (_query.trim().isEmpty) return true;
      final q = _query.trim().toLowerCase();
      final name = (company['name'] as String).toLowerCase();
      final skills = List<String>.from(company['skills'] as List)
          .map((s) => s.toLowerCase());
      return name.contains(q) || skills.any((s) => s.contains(q));
    }).toList();

    final tabs = [
      (label: 'JD & Skill Gap', icon: Icons.compare_arrows_rounded),
      (label: 'Job Matches', icon: Icons.work_history_outlined),
      (label: 'Career Roadmap', icon: Icons.route_outlined),
      (label: 'Companies', icon: Icons.business_outlined),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Career Hub')),
      body: SingleChildScrollView(
        child: ResponsiveContainer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (int i = 0; i < tabs.length; i++)
                      ChoiceChip(
                        avatar: Icon(tabs[i].icon, size: 18),
                        label: Text(tabs[i].label),
                        selected: _sectionIndex == i,
                        onSelected: (_) => setState(() => _sectionIndex = i),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_sectionIndex == 0)
                JobMatchDashboard(
                  analyzerService: widget.analyzerService,
                  onOpenUpload: widget.onNavigateTab != null
                      ? () => widget.onNavigateTab!(1)
                      : null,
                )
              else if (_sectionIndex == 1)
                JobRecommendationsView(
                  analyzerService: widget.analyzerService,
                )
              else if (_sectionIndex == 2)
                CareerRoadmapView(
                  analyzerService: widget.analyzerService,
                )
              else ...[
                AppTextField(
                  label: 'Search companies or skills',
                  hint: 'e.g. Google, python, api',
                  prefixIcon: Icons.search,
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 16),
                if (latest == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: AppErrorBanner(
                      isWarning: true,
                      message:
                          'Upload and analyze a resume to see your personalized match percentage for each company.',
                      onRetry: widget.onNavigateTab != null
                          ? () => widget.onNavigateTab!(1)
                          : null,
                    ),
                  ),
                if (filtered.isEmpty)
                  const AppEmptyState(
                    icon: Icons.search_off,
                    title: 'No Matching Companies',
                    description: 'Try a different company name or skill keyword.',
                  )
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 760 ? 2 : 1;
                      final spacing = 12.0;
                      final width =
                          (constraints.maxWidth - spacing * (cols - 1)) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: filtered.map((company) {
                          final name = company['name'] as String;
                          final req =
                              List<String>.from(company['skills'] as List);
                          final matched =
                              req.where((s) => foundSkills.contains(s)).toList();
                          final pct = req.isEmpty
                              ? 0
                              : (matched.length / req.length * 100).toInt();

                          return SizedBox(
                            width: width,
                            child: AppCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(name,
                                          style: theme.textTheme.titleLarge),
                                      if (latest != null)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primaryBlue
                                                .withValues(alpha: 0.12),
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                          child: Text(
                                            '$pct% match',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme.colorScheme.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Required Core Skills',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: req.map((skill) {
                                      final hasSkill =
                                          foundSkills.contains(skill);
                                      return Chip(
                                        avatar: latest == null
                                            ? null
                                            : Icon(
                                                hasSkill
                                                    ? Icons.check_circle
                                                    : Icons
                                                        .radio_button_unchecked,
                                                size: 16,
                                                color: hasSkill
                                                    ? AppTheme.successGreen
                                                    : theme.hintColor,
                                              ),
                                        label: Text(skill.toUpperCase()),
                                      );
                                    }).toList(),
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
            ],
          ),
        ),
      ),
    );
  }
}
