import 'ai_resume_analysis.dart';
import 'parsed_resume.dart';

/// Match details for a single target company.
class CompanyMatch {
  final String companyName;
  final List<String> requiredSkills;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final int matchPercentage;

  const CompanyMatch({
    required this.companyName,
    required this.requiredSkills,
    required this.matchedSkills,
    required this.missingSkills,
    required this.matchPercentage,
  });
}

/// Structured output of a resume analysis run.
class ResumeAnalysisResult {
  final String fileName;
  final String extractedText;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final List<CompanyMatch> companyMatches;
  final DateTime analyzedAt;
  final ParsedResumeData? parsedResume;
  final AiResumeAnalysis? aiAnalysis;
  final String? aiErrorMessage;

  const ResumeAnalysisResult({
    required this.fileName,
    required this.extractedText,
    required this.matchedSkills,
    required this.missingSkills,
    required this.companyMatches,
    required this.analyzedAt,
    this.parsedResume,
    this.aiAnalysis,
    this.aiErrorMessage,
  });

  /// Copies the result with updated AI analysis or error status.
  ResumeAnalysisResult copyWith({
    AiResumeAnalysis? aiAnalysis,
    String? aiErrorMessage,
  }) {
    return ResumeAnalysisResult(
      fileName: fileName,
      extractedText: extractedText,
      matchedSkills: matchedSkills,
      missingSkills: missingSkills,
      companyMatches: companyMatches,
      analyzedAt: analyzedAt,
      parsedResume: parsedResume,
      aiAnalysis: aiAnalysis ?? this.aiAnalysis,
      aiErrorMessage: aiErrorMessage,
    );
  }

  /// Highest match percentage across evaluated companies.
  int get topMatchPercentage {
    if (companyMatches.isEmpty) return 0;
    return companyMatches
        .map((c) => c.matchPercentage)
        .reduce((a, b) => a > b ? a : b);
  }

  /// Company with the highest match percentage, or null if none.
  CompanyMatch? get topCompany {
    if (companyMatches.isEmpty) return null;
    return companyMatches.reduce(
      (best, next) =>
          next.matchPercentage > best.matchPercentage ? next : best,
    );
  }

  /// Legacy formatted text summary compatible with [AIService.analyzeWithCompanies].
  String toFormattedSummary() {
    final buffer = StringBuffer();
    buffer.writeln('Skills: ${matchedSkills.join(", ")}');
    buffer.writeln();
    buffer.writeln('Company Matches:');
    for (final company in companyMatches) {
      buffer.writeln('${company.companyName} → ${company.matchPercentage}%');
    }
    return buffer.toString().trimRight();
  }
}
