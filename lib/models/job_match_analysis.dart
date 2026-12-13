/// Supported career roles for Phase 5 role-based skill gap analysis.
class JobRoleConstants {
  JobRoleConstants._();

  static const List<String> supportedRoles = [
    'AI Engineer',
    'Machine Learning Engineer',
    'Data Analyst',
    'Python Developer',
    'Software Developer',
    'Flutter Developer',
    'Data Scientist',
  ];
}

enum SkillMatchStatus { matched, partial, missing }

/// Evidence for a single required skill in the candidate's resume.
class SkillEvidenceItem {
  final String skill;
  final SkillMatchStatus status;
  final String evidence;
  final String? recommendation;

  const SkillEvidenceItem({
    required this.skill,
    required this.status,
    required this.evidence,
    this.recommendation,
  });

  factory SkillEvidenceItem.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['status'] as String?)?.trim() ?? 'missing';
    final status = switch (rawStatus) {
      'matched' => SkillMatchStatus.matched,
      'partial' => SkillMatchStatus.partial,
      _ => SkillMatchStatus.missing,
    };
    return SkillEvidenceItem(
      skill: (json['skill'] as String?)?.trim() ?? '',
      status: status,
      evidence: (json['evidence'] as String?)?.trim() ?? '',
      recommendation: (json['recommendation'] as String?)?.trim(),
    );
  }
}

/// Qualification alignment result (`met`, `partial`, or `missing`).
class QualificationCheck {
  final String requirement;
  final String status;
  final String evidence;

  const QualificationCheck({
    required this.requirement,
    required this.status,
    required this.evidence,
  });

  factory QualificationCheck.fromJson(Map<String, dynamic> json) {
    return QualificationCheck(
      requirement: (json['requirement'] as String?)?.trim() ?? '',
      status: (json['status'] as String?)?.trim() ?? 'missing',
      evidence: (json['evidence'] as String?)?.trim() ?? '',
    );
  }
}

/// Recommended portfolio project targeting gap skills.
class RecommendedProject {
  final String title;
  final String description;
  final List<String> targetSkills;
  final String estimatedScope;

  const RecommendedProject({
    required this.title,
    required this.description,
    required this.targetSkills,
    required this.estimatedScope,
  });

  factory RecommendedProject.fromJson(Map<String, dynamic> json) {
    final rawSkills = json['target_skills'];
    final skills = rawSkills is List
        ? rawSkills.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
        : <String>[];
    return RecommendedProject(
      title: (json['title'] as String?)?.trim() ?? '',
      description: (json['description'] as String?)?.trim() ?? '',
      targetSkills: skills,
      estimatedScope: (json['estimated_scope'] as String?)?.trim() ?? '',
    );
  }
}

/// Transparent arithmetic breakdown explaining how compatibility was scored.
class ScoringExplanation {
  final String formula;
  final int skillsScore;
  final int qualificationsScore;
  final double skillsWeight;
  final double qualificationsWeight;
  final double matchedCredit;
  final double partialCredit;
  final int totalRequiredSkills;
  final List<String> notes;

  const ScoringExplanation({
    required this.formula,
    required this.skillsScore,
    required this.qualificationsScore,
    required this.skillsWeight,
    required this.qualificationsWeight,
    required this.matchedCredit,
    required this.partialCredit,
    required this.totalRequiredSkills,
    required this.notes,
  });

  factory ScoringExplanation.fromJson(Map<String, dynamic> json) {
    final rawNotes = json['notes'];
    return ScoringExplanation(
      formula: (json['formula'] as String?)?.trim() ?? '',
      skillsScore: ((json['skills_score'] as num?) ?? 0).round(),
      qualificationsScore: ((json['qualifications_score'] as num?) ?? 0).round(),
      skillsWeight: ((json['skills_weight'] as num?) ?? 1.0).toDouble(),
      qualificationsWeight:
          ((json['qualifications_weight'] as num?) ?? 0.0).toDouble(),
      matchedCredit: ((json['matched_credit'] as num?) ?? 0.0).toDouble(),
      partialCredit: ((json['partial_credit'] as num?) ?? 0.0).toDouble(),
      totalRequiredSkills: ((json['total_required_skills'] as num?) ?? 0).round(),
      notes: rawNotes is List
          ? rawNotes.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList()
          : const [],
    );
  }
}

/// Full Phase 5 response for Job Description Matching & Skill Gap Analysis.
class JobMatchAnalysis {
  final String? targetRole;
  final List<String> availableRoles;
  final int compatibilityScore;
  final List<String> extractedRequiredSkills;
  final List<QualificationCheck> extractedQualifications;
  final List<SkillEvidenceItem> matchingSkills;
  final List<SkillEvidenceItem> partiallyDemonstratedSkills;
  final List<SkillEvidenceItem> missingSkills;
  final List<String> recommendedSkillsToLearn;
  final List<RecommendedProject> recommendedProjects;
  final ScoringExplanation scoringExplanation;
  final bool aiEnriched;

  const JobMatchAnalysis({
    required this.targetRole,
    required this.availableRoles,
    required this.compatibilityScore,
    required this.extractedRequiredSkills,
    required this.extractedQualifications,
    required this.matchingSkills,
    required this.partiallyDemonstratedSkills,
    required this.missingSkills,
    required this.recommendedSkillsToLearn,
    required this.recommendedProjects,
    required this.scoringExplanation,
    required this.aiEnriched,
  });

  factory JobMatchAnalysis.fromJson(Map<String, dynamic> json) {
    final rawScore = json['compatibility_score'];
    if (rawScore is! num) {
      throw const FormatException('Missing compatibility_score.');
    }
    final score = rawScore.round();
    if (score < 0 || score > 100) {
      throw FormatException('compatibility_score out of range: $score.');
    }

    List<String> readStrings(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).toList();
    }

    List<SkillEvidenceItem> readSkillItems(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(SkillEvidenceItem.fromJson)
          .toList();
    }

    final rawQuals = json['extracted_qualifications'];
    final quals = rawQuals is List
        ? rawQuals
            .whereType<Map<String, dynamic>>()
            .map(QualificationCheck.fromJson)
            .toList()
        : <QualificationCheck>[];

    final rawProjects = json['recommended_projects'];
    final projects = rawProjects is List
        ? rawProjects
            .whereType<Map<String, dynamic>>()
            .map(RecommendedProject.fromJson)
            .toList()
        : <RecommendedProject>[];

    final explanationRaw = json['scoring_explanation'];
    if (explanationRaw is! Map<String, dynamic>) {
      throw const FormatException('Missing scoring_explanation object.');
    }

    return JobMatchAnalysis(
      targetRole: (json['target_role'] as String?)?.trim(),
      availableRoles: readStrings('available_roles'),
      compatibilityScore: score,
      extractedRequiredSkills: readStrings('extracted_required_skills'),
      extractedQualifications: quals,
      matchingSkills: readSkillItems('matching_skills'),
      partiallyDemonstratedSkills: readSkillItems('partially_demonstrated_skills'),
      missingSkills: readSkillItems('missing_skills'),
      recommendedSkillsToLearn: readStrings('recommended_skills_to_learn'),
      recommendedProjects: projects,
      scoringExplanation: ScoringExplanation.fromJson(explanationRaw),
      aiEnriched: (json['ai_enriched'] as bool?) ?? false,
    );
  }
}
