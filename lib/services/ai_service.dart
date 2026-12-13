import '../data/company_data.dart';
import '../models/parsed_resume.dart';
import '../models/resume_analysis.dart';

/// Local skill extraction and company match scoring service.
class AIService {
  static const List<String> knownSkills = [
    'python',
    'java',
    'flutter',
    'node',
    'mongodb',
    'sql',
    'html',
    'css',
    'react',
    'api',
  ];

  /// Extracts skills and computes per-company match percentages.
  ///
  /// When [parsedResume] is provided, user-edited skills and sections are
  /// combined with [text] so corrections immediately update match results.
  static Future<ResumeAnalysisResult> analyzeDetailed(
    String text, {
    String fileName = 'Resume.pdf',
    ParsedResumeData? parsedResume,
  }) async {
    final effectiveText =
        parsedResume != null ? parsedResume.toCombinedAnalysisText() : text;
    final lower = effectiveText.toLowerCase();
    final found = <String>[];
    final missing = <String>[];

    for (final skill in knownSkills) {
      if (lower.contains(skill)) {
        found.add(skill);
      } else {
        missing.add(skill);
      }
    }

    final matches = <CompanyMatch>[];
    for (final company in CompanyData.companies) {
      final name = company['name'] as String;
      final req = List<String>.from(company['skills'] as List);
      final matched = req.where((s) => found.contains(s)).toList();
      final missingReq = req.where((s) => !found.contains(s)).toList();
      final percentage =
          req.isEmpty ? 0 : (matched.length / req.length * 100).toInt();

      matches.add(
        CompanyMatch(
          companyName: name,
          requiredSkills: req,
          matchedSkills: matched,
          missingSkills: missingReq,
          matchPercentage: percentage,
        ),
      );
    }

    matches.sort((a, b) => b.matchPercentage.compareTo(a.matchPercentage));

    return ResumeAnalysisResult(
      fileName: fileName,
      extractedText: text,
      matchedSkills: found,
      missingSkills: missing,
      companyMatches: matches,
      analyzedAt: DateTime.now(),
      parsedResume: parsedResume,
    );
  }

  /// Preserved text summary API for resume analysis.
  static Future<String> analyzeWithCompanies(String text) async {
    final detailed = await analyzeDetailed(text);
    return detailed.toFormattedSummary();
  }
}
