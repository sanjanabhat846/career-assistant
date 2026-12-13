/// Six-dimension ATS compatibility scores returned by the FastAPI backend.
class AtsBreakdown {
  final int sectionCompleteness;
  final int keywordRelevance;
  final int jobDescriptionAlignment;
  final int readability;
  final int formattingCompatibility;
  final int skillsRelevance;

  const AtsBreakdown({
    required this.sectionCompleteness,
    required this.keywordRelevance,
    required this.jobDescriptionAlignment,
    required this.readability,
    required this.formattingCompatibility,
    required this.skillsRelevance,
  });

  factory AtsBreakdown.fromJson(Map<String, dynamic> json) {
    int readScore(String key) {
      final raw = json[key];
      if (raw is! num) {
        throw FormatException('Missing or invalid ATS breakdown field "$key".');
      }
      final val = raw.round();
      if (val < 0 || val > 100) {
        throw FormatException('ATS score "$key" out of range (0..100): $val.');
      }
      return val;
    }

    return AtsBreakdown(
      sectionCompleteness: readScore('section_completeness'),
      keywordRelevance: readScore('keyword_relevance'),
      jobDescriptionAlignment: readScore('job_description_alignment'),
      readability: readScore('readability'),
      formattingCompatibility: readScore('formatting_compatibility'),
      skillsRelevance: readScore('skills_relevance'),
    );
  }
}

/// Section-level qualitative feedback from the AI resume analyzer.
class SectionFeedback {
  final String education;
  final String skills;
  final String experience;
  final String projects;
  final String certifications;

  const SectionFeedback({
    required this.education,
    required this.skills,
    required this.experience,
    required this.projects,
    required this.certifications,
  });

  factory SectionFeedback.fromJson(Map<String, dynamic> json) {
    String readText(String key) {
      final val = json[key];
      if (val is! String || val.trim().isEmpty) {
        throw FormatException('Missing section feedback for "$key".');
      }
      return val.trim();
    }

    return SectionFeedback(
      education: readText('education'),
      skills: readText('skills'),
      experience: readText('experience'),
      projects: readText('projects'),
      certifications: readText('certifications'),
    );
  }
}

/// Complete AI-powered resume & ATS compatibility response from FastAPI.
class AiResumeAnalysis {
  final int overallScore;
  final int atsScore;
  final AtsBreakdown atsBreakdown;
  final SectionFeedback sectionFeedback;
  final List<String> strengths;
  final List<String> weaknesses;
  final List<String> missingSections;
  final List<String> grammarAndWritingSuggestions;
  final List<String> formattingAndReadabilityIssues;
  final List<String> actionableSuggestions;
  final List<String> matchedKeywords;
  final List<String> missingKeywords;
  final String provider;
  final String model;
  final String disclaimer;

  const AiResumeAnalysis({
    required this.overallScore,
    required this.atsScore,
    required this.atsBreakdown,
    required this.sectionFeedback,
    required this.strengths,
    required this.weaknesses,
    required this.missingSections,
    required this.grammarAndWritingSuggestions,
    required this.formattingAndReadabilityIssues,
    required this.actionableSuggestions,
    required this.matchedKeywords,
    required this.missingKeywords,
    required this.provider,
    required this.model,
    required this.disclaimer,
  });

  factory AiResumeAnalysis.fromJson(Map<String, dynamic> json) {
    int readScore(String key) {
      final raw = json[key];
      if (raw is! num) {
        throw FormatException('Missing or invalid score "$key".');
      }
      final val = raw.round();
      if (val < 0 || val > 100) {
        throw FormatException('Score "$key" out of range (0..100): $val.');
      }
      return val;
    }

    List<String> readList(String key) {
      final raw = json[key];
      if (raw == null) return const [];
      if (raw is! List) {
        throw FormatException('Expected list for "$key".');
      }
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final breakdownRaw = json['ats_breakdown'];
    final feedbackRaw = json['section_feedback'];
    if (breakdownRaw is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid "ats_breakdown" object.');
    }
    if (feedbackRaw is! Map<String, dynamic>) {
      throw const FormatException(
        'Missing or invalid "section_feedback" object.',
      );
    }

    return AiResumeAnalysis(
      overallScore: readScore('overall_score'),
      atsScore: readScore('ats_score'),
      atsBreakdown: AtsBreakdown.fromJson(breakdownRaw),
      sectionFeedback: SectionFeedback.fromJson(feedbackRaw),
      strengths: readList('strengths'),
      weaknesses: readList('weaknesses'),
      missingSections: readList('missing_sections'),
      grammarAndWritingSuggestions: readList('grammar_and_writing_suggestions'),
      formattingAndReadabilityIssues:
          readList('formatting_and_readability_issues'),
      actionableSuggestions: readList('actionable_suggestions'),
      matchedKeywords: readList('matched_keywords'),
      missingKeywords: readList('missing_keywords'),
      provider: (json['provider'] as String?)?.trim() ?? 'unknown',
      model: (json['model'] as String?)?.trim() ?? 'unknown',
      disclaimer: (json['disclaimer'] as String?)?.trim() ??
          'Analysis is grounded strictly in the provided resume text.',
    );
  }
}
