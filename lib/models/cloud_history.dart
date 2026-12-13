import '../models/parsed_resume.dart';
import '../models/resume_analysis.dart';

/// Structured resume metadata & sanitized parsed content stored in Firestore
/// under `users/{uid}/resumes/{id}`.
class StoredResumeRecord {
  final String id;
  final String uid;
  final String fileName;
  final String storagePath;
  final int sizeBytes;
  final int pageCount;
  final String candidateName;
  final List<String> skills;
  final List<String> education;
  final List<String> experience;
  final List<String> projects;
  final List<String> internships;
  final List<String> certifications;
  final DateTime createdAt;
  final DateTime updatedAt;

  const StoredResumeRecord({
    required this.id,
    required this.uid,
    required this.fileName,
    required this.storagePath,
    required this.sizeBytes,
    required this.pageCount,
    this.candidateName = '',
    this.skills = const [],
    this.education = const [],
    this.experience = const [],
    this.projects = const [],
    this.internships = const [],
    this.certifications = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  factory StoredResumeRecord.fromUpload({
    required String id,
    required String uid,
    required ResumeFileInfo fileInfo,
    required String storagePath,
    ParsedResumeData? parsed,
  }) {
    final now = DateTime.now().toUtc();
    return StoredResumeRecord(
      id: id,
      uid: uid,
      fileName: fileInfo.fileName,
      storagePath: storagePath,
      sizeBytes: fileInfo.sizeBytes,
      pageCount: fileInfo.pageCount,
      candidateName: parsed?.name ?? '',
      skills: List<String>.from(parsed?.skills ?? const []),
      education: List<String>.from(parsed?.education ?? const []),
      experience: List<String>.from(parsed?.experience ?? const []),
      projects: List<String>.from(parsed?.projects ?? const []),
      internships: List<String>.from(parsed?.internships ?? const []),
      certifications: List<String>.from(parsed?.certifications ?? const []),
      createdAt: now,
      updatedAt: now,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'fileName': fileName,
        'storagePath': storagePath,
        'sizeBytes': sizeBytes,
        'pageCount': pageCount,
        'candidateName': candidateName,
        'skills': skills,
        'education': education,
        'experience': experience,
        'projects': projects,
        'internships': internships,
        'certifications': certifications,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory StoredResumeRecord.fromMap(Map<String, dynamic> map) {
    List<String> readStrings(String key) {
      final raw = map[key];
      if (raw is! List) return const [];
      return raw.map((e) => e.toString()).toList();
    }

    return StoredResumeRecord(
      id: (map['id'] as String?) ?? '',
      uid: (map['uid'] as String?) ?? '',
      fileName: (map['fileName'] as String?) ?? 'Resume.pdf',
      storagePath: (map['storagePath'] as String?) ?? '',
      sizeBytes: ((map['sizeBytes'] as num?) ?? 0).toInt(),
      pageCount: ((map['pageCount'] as num?) ?? 1).toInt(),
      candidateName: (map['candidateName'] as String?) ?? '',
      skills: readStrings('skills'),
      education: readStrings('education'),
      experience: readStrings('experience'),
      projects: readStrings('projects'),
      internships: readStrings('internships'),
      certifications: readStrings('certifications'),
      createdAt: DateTime.tryParse((map['createdAt'] as String?) ?? '') ??
          DateTime.now().toUtc(),
      updatedAt: DateTime.tryParse((map['updatedAt'] as String?) ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// Persisted analysis report linked to a [StoredResumeRecord] under
/// `users/{uid}/analysis_reports/{id}`.
class StoredAnalysisReport {
  final String id;
  final String uid;
  final String resumeId;
  final String fileName;
  final int overallScore;
  final int atsScore;
  final String topCompanyName;
  final int topCompanyScore;
  final List<String> matchedSkills;
  final List<String> missingSkills;
  final Map<String, int> atsBreakdown;
  final DateTime analyzedAt;

  const StoredAnalysisReport({
    required this.id,
    required this.uid,
    required this.resumeId,
    required this.fileName,
    required this.overallScore,
    required this.atsScore,
    required this.topCompanyName,
    required this.topCompanyScore,
    this.matchedSkills = const [],
    this.missingSkills = const [],
    this.atsBreakdown = const {},
    required this.analyzedAt,
  });

  factory StoredAnalysisReport.fromAnalysis({
    required String id,
    required String uid,
    required String resumeId,
    required ResumeAnalysisResult result,
  }) {
    final ai = result.aiAnalysis;
    final top = result.topCompany;
    return StoredAnalysisReport(
      id: id,
      uid: uid,
      resumeId: resumeId,
      fileName: result.fileName,
      overallScore: ai?.overallScore ?? result.topMatchPercentage,
      atsScore: ai?.atsScore ?? result.topMatchPercentage,
      topCompanyName: top?.companyName ?? 'N/A',
      topCompanyScore: top?.matchPercentage ?? 0,
      matchedSkills: List<String>.from(result.matchedSkills),
      missingSkills: List<String>.from(result.missingSkills),
      atsBreakdown: ai == null
          ? const {}
          : {
              'section_completeness': ai.atsBreakdown.sectionCompleteness,
              'keyword_relevance': ai.atsBreakdown.keywordRelevance,
              'job_description_alignment':
                  ai.atsBreakdown.jobDescriptionAlignment,
              'readability': ai.atsBreakdown.readability,
              'formatting_compatibility':
                  ai.atsBreakdown.formattingCompatibility,
              'skills_relevance': ai.atsBreakdown.skillsRelevance,
            },
      analyzedAt: result.analyzedAt.toUtc(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'resumeId': resumeId,
        'fileName': fileName,
        'overallScore': overallScore,
        'atsScore': atsScore,
        'topCompanyName': topCompanyName,
        'topCompanyScore': topCompanyScore,
        'matchedSkills': matchedSkills,
        'missingSkills': missingSkills,
        'atsBreakdown': atsBreakdown,
        'analyzedAt': analyzedAt.toIso8601String(),
      };

  factory StoredAnalysisReport.fromMap(Map<String, dynamic> map) {
    List<String> readStrings(String key) {
      final raw = map[key];
      if (raw is! List) return const [];
      return raw.map((e) => e.toString()).toList();
    }

    final rawBreakdown = map['atsBreakdown'];
    final breakdown = <String, int>{};
    if (rawBreakdown is Map) {
      for (final entry in rawBreakdown.entries) {
        if (entry.value is num) {
          breakdown[entry.key.toString()] = (entry.value as num).round();
        }
      }
    }

    return StoredAnalysisReport(
      id: (map['id'] as String?) ?? '',
      uid: (map['uid'] as String?) ?? '',
      resumeId: (map['resumeId'] as String?) ?? '',
      fileName: (map['fileName'] as String?) ?? 'Resume.pdf',
      overallScore: ((map['overallScore'] as num?) ?? 0).round(),
      atsScore: ((map['atsScore'] as num?) ?? 0).round(),
      topCompanyName: (map['topCompanyName'] as String?) ?? 'N/A',
      topCompanyScore: ((map['topCompanyScore'] as num?) ?? 0).round(),
      matchedSkills: readStrings('matchedSkills'),
      missingSkills: readStrings('missingSkills'),
      atsBreakdown: breakdown,
      analyzedAt: DateTime.tryParse((map['analyzedAt'] as String?) ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// User activity timeline item stored under `users/{uid}/activity/{id}`.
class ActivityLogEntry {
  final String id;
  final String uid;
  final String action;
  final String title;
  final String subtitle;
  final DateTime timestamp;

  const ActivityLogEntry({
    required this.id,
    required this.uid,
    required this.action,
    required this.title,
    required this.subtitle,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'uid': uid,
        'action': action,
        'title': title,
        'subtitle': subtitle,
        'timestamp': timestamp.toIso8601String(),
      };

  factory ActivityLogEntry.fromMap(Map<String, dynamic> map) {
    return ActivityLogEntry(
      id: (map['id'] as String?) ?? '',
      uid: (map['uid'] as String?) ?? '',
      action: (map['action'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      subtitle: (map['subtitle'] as String?) ?? '',
      timestamp: DateTime.tryParse((map['timestamp'] as String?) ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

/// Comparison deltas between an older and newer [StoredAnalysisReport].
class ScoreComparisonResult {
  final StoredAnalysisReport older;
  final StoredAnalysisReport newer;
  final int overallDelta;
  final int atsDelta;
  final int companyDelta;
  final List<String> newSkillsGained;

  const ScoreComparisonResult({
    required this.older,
    required this.newer,
    required this.overallDelta,
    required this.atsDelta,
    required this.companyDelta,
    required this.newSkillsGained,
  });

  factory ScoreComparisonResult.compare({
    required StoredAnalysisReport older,
    required StoredAnalysisReport newer,
  }) {
    final oldSkills = older.matchedSkills.map((s) => s.toLowerCase()).toSet();
    final gained = newer.matchedSkills
        .where((s) => !oldSkills.contains(s.toLowerCase()))
        .toList();

    return ScoreComparisonResult(
      older: older,
      newer: newer,
      overallDelta: newer.overallScore - older.overallScore,
      atsDelta: newer.atsScore - older.atsScore,
      companyDelta: newer.topCompanyScore - older.topCompanyScore,
      newSkillsGained: gained,
    );
  }
}
