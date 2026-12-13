import 'job_match_analysis.dart';

/// Learning resource linked to a milestone skill.
class LearningResourceItem {
  final String title;
  final String provider;
  final String url;
  final String skill;

  const LearningResourceItem({
    required this.title,
    required this.provider,
    required this.url,
    required this.skill,
  });

  factory LearningResourceItem.fromJson(Map<String, dynamic> json) {
    return LearningResourceItem(
      title: (json['title'] as String?)?.trim() ?? '',
      provider: (json['provider'] as String?)?.trim() ?? '',
      url: (json['url'] as String?)?.trim() ?? '',
      skill: (json['skill'] as String?)?.trim() ?? '',
    );
  }
}

/// Single trackable learning stage milestone.
class RoadmapMilestone {
  final String id;
  final String stage;
  final String title;
  final String description;
  final List<String> skillsCovered;
  final String estimatedDuration;
  final List<LearningResourceItem> resources;

  const RoadmapMilestone({
    required this.id,
    required this.stage,
    required this.title,
    required this.description,
    required this.skillsCovered,
    required this.estimatedDuration,
    required this.resources,
  });

  factory RoadmapMilestone.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['skills_covered'];
    final rawResources = json['resources'];

    return RoadmapMilestone(
      id: (json['id'] as String?)?.trim() ?? '',
      stage: (json['stage'] as String?)?.trim() ?? '',
      title: (json['title'] as String?)?.trim() ?? '',
      description: (json['description'] as String?)?.trim() ?? '',
      skillsCovered: rawSkills is List
          ? rawSkills
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toList()
          : const [],
      estimatedDuration: (json['estimated_duration'] as String?)?.trim() ?? '',
      resources: rawResources is List
          ? rawResources
              .whereType<Map<String, dynamic>>()
              .map(LearningResourceItem.fromJson)
              .toList()
          : const [],
    );
  }
}

/// Complete career roadmap payload returned by `/api/v1/career-roadmap`.
class CareerRoadmapResult {
  final String targetCareer;
  final List<String> availableCareers;
  final List<String> missingTechnicalSkills;
  final List<String> coveredSkills;
  final List<RoadmapMilestone> milestones;
  final List<RecommendedProject> recommendedProjects;

  const CareerRoadmapResult({
    required this.targetCareer,
    required this.availableCareers,
    required this.missingTechnicalSkills,
    required this.coveredSkills,
    required this.milestones,
    required this.recommendedProjects,
  });

  factory CareerRoadmapResult.fromJson(Map<String, dynamic> json) {
    List<String> readStrings(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final rawMilestones = json['milestones'];
    if (rawMilestones is! List) {
      throw const FormatException('Missing milestones list.');
    }

    final rawProjects = json['recommended_projects'];

    return CareerRoadmapResult(
      targetCareer: (json['target_career'] as String?)?.trim() ?? '',
      availableCareers: readStrings('available_careers'),
      missingTechnicalSkills: readStrings('missing_technical_skills'),
      coveredSkills: readStrings('covered_skills'),
      milestones: rawMilestones
          .whereType<Map<String, dynamic>>()
          .map(RoadmapMilestone.fromJson)
          .toList(),
      recommendedProjects: rawProjects is List
          ? rawProjects
              .whereType<Map<String, dynamic>>()
              .map(RecommendedProject.fromJson)
              .toList()
          : const [],
    );
  }
}
