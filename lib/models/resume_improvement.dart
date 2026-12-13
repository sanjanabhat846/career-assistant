import 'parsed_resume.dart';

/// User decision on an individual AI rewrite suggestion.
enum SuggestionDecision { pending, accepted, rejected }

/// Single before-and-after rewrite suggestion returned by `/api/v1/improve-resume`.
class ResumeImprovementSuggestion {
  final String id;
  final String category;
  final String title;
  final String originalText;
  final String improvedText;
  final String reason;
  final List<String> actionVerbsSuggested;
  final String factualPreservationNote;

  const ResumeImprovementSuggestion({
    required this.id,
    required this.category,
    required this.title,
    required this.originalText,
    required this.improvedText,
    required this.reason,
    required this.actionVerbsSuggested,
    required this.factualPreservationNote,
  });

  String get categoryLabel => switch (category) {
        'summary' => 'Professional Summary',
        'project' => 'Project',
        'experience' => 'Experience',
        'internship' => 'Internship',
        'action_verbs' => 'Action Verbs',
        'grammar' => 'Grammar & Readability',
        'role_specific' => 'Role-Specific',
        _ => category,
      };

  factory ResumeImprovementSuggestion.fromJson(Map<String, dynamic> json) {
    String req(String key) {
      final val = json[key];
      if (val is! String || val.trim().isEmpty) {
        throw FormatException('Missing suggestion field "$key".');
      }
      return val.trim();
    }

    final rawVerbs = json['action_verbs_suggested'];
    final verbs = rawVerbs is List
        ? rawVerbs
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList()
        : <String>[];

    return ResumeImprovementSuggestion(
      id: req('id'),
      category: req('category'),
      title: req('title'),
      originalText: req('original_text'),
      improvedText: req('improved_text'),
      reason: req('reason'),
      actionVerbsSuggested: verbs,
      factualPreservationNote:
          (json['factual_preservation_note'] as String?)?.trim() ??
              'Preserves original facts without adding unverified claims.',
    );
  }
}

/// Complete response from `/api/v1/improve-resume`.
class ResumeImprovementResult {
  final String? targetRole;
  final String? improvedSummary;
  final List<ResumeImprovementSuggestion> suggestions;
  final List<String> grammarAndReadabilityNotes;
  final List<String> roleSpecificTips;
  final String provider;
  final String model;
  final String disclaimer;

  const ResumeImprovementResult({
    required this.targetRole,
    required this.improvedSummary,
    required this.suggestions,
    required this.grammarAndReadabilityNotes,
    required this.roleSpecificTips,
    required this.provider,
    required this.model,
    required this.disclaimer,
  });

  factory ResumeImprovementResult.fromJson(Map<String, dynamic> json) {
    final rawSuggestions = json['suggestions'];
    if (rawSuggestions is! List || rawSuggestions.isEmpty) {
      throw const FormatException('Missing or empty "suggestions" list.');
    }

    List<String> readStrings(String key) {
      final raw = json[key];
      if (raw is! List) return const [];
      return raw
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    return ResumeImprovementResult(
      targetRole: (json['target_role'] as String?)?.trim(),
      improvedSummary: (json['improved_summary'] as String?)?.trim(),
      suggestions: rawSuggestions
          .whereType<Map<String, dynamic>>()
          .map(ResumeImprovementSuggestion.fromJson)
          .toList(),
      grammarAndReadabilityNotes: readStrings('grammar_and_readability_notes'),
      roleSpecificTips: readStrings('role_specific_tips'),
      provider: (json['provider'] as String?)?.trim() ?? 'unknown',
      model: (json['model'] as String?)?.trim() ?? 'unknown',
      disclaimer: (json['disclaimer'] as String?)?.trim() ??
          'Rewrites preserve original facts without inventing claims.',
    );
  }

  /// Applies only accepted suggestions to [baseResumeText] and [baseParsed].
  ({String updatedText, ParsedResumeData? updatedParsed}) applyAccepted({
    required String baseResumeText,
    ParsedResumeData? baseParsed,
    required Map<String, SuggestionDecision> decisions,
  }) {
    var updatedText = baseResumeText;
    var updatedParsed = baseParsed;

    for (final suggestion in suggestions) {
      if (decisions[suggestion.id] != SuggestionDecision.accepted) continue;

      if (updatedText.contains(suggestion.originalText)) {
        updatedText = updatedText.replaceFirst(
          suggestion.originalText,
          suggestion.improvedText,
        );
      } else if (suggestion.category == 'summary') {
        updatedText = 'Summary\n${suggestion.improvedText}\n\n$updatedText';
      } else {
        updatedText = '$updatedText\n${suggestion.improvedText}';
      }

      if (updatedParsed != null) {
        updatedParsed = _applyToParsed(updatedParsed, suggestion);
      }
    }

    if (updatedParsed != null) {
      updatedParsed = updatedParsed.copyWith(rawText: updatedText.trim());
    }

    return (updatedText: updatedText.trim(), updatedParsed: updatedParsed);
  }

  ParsedResumeData _applyToParsed(
    ParsedResumeData parsed,
    ResumeImprovementSuggestion s,
  ) {
    List<String> replaceInList(List<String> items) {
      return items
          .map(
            (item) => item.contains(s.originalText)
                ? item.replaceFirst(s.originalText, s.improvedText)
                : item,
          )
          .toList();
    }

    return parsed.copyWith(
      projects: replaceInList(parsed.projects),
      experience: replaceInList(parsed.experience),
      internships: replaceInList(parsed.internships),
      education: replaceInList(parsed.education),
      certifications: replaceInList(parsed.certifications),
    );
  }
}
