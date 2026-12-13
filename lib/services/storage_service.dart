import 'package:flutter/foundation.dart';
import '../models/career_roadmap.dart';
import '../models/interview_prep.dart';
import '../models/job_recommendation.dart';
import '../models/parsed_resume.dart';
import '../models/resume_analysis.dart';
import '../models/resume_builder.dart';

/// In-memory session store for resume analyses, improved text, job cache,
/// roadmap milestones, interview performance history, and Resume Builder versions.
class StorageService extends ChangeNotifier {
  final List<ResumeAnalysisResult> _history = [];
  final Set<String> _completedMilestoneIds = {};
  final List<InterviewHistoryEntry> _interviewHistory = [];
  final List<ResumeDocumentVersion> _resumeVersions = [];
  List<JobListingItem> _latestJobRecommendations = [];
  CareerRoadmapResult? _latestRoadmap;
  String? _savedImprovedText;
  ParsedResumeData? _savedImprovedParsed;
  DateTime? _lastImprovedSavedAt;

  /// All analyses performed during the session, newest first.
  List<ResumeAnalysisResult> get analyses => List.unmodifiable(_history);

  /// Most recent analysis, or `null` if none has been run yet.
  ResumeAnalysisResult? get latestAnalysis =>
      _history.isEmpty ? null : _history.first;

  /// Most recently saved improved resume text from Phase 6, if any.
  String? get savedImprovedText => _savedImprovedText;

  /// Most recently saved improved parsed resume data, if any.
  ParsedResumeData? get savedImprovedParsed => _savedImprovedParsed;

  /// Timestamp when improved resume content was last saved.
  DateTime? get lastImprovedSavedAt => _lastImprovedSavedAt;

  /// Completed milestone IDs across career roadmaps.
  Set<String> get completedMilestoneIds =>
      Set.unmodifiable(_completedMilestoneIds);

  /// Number of completed milestones across roadmaps.
  int get totalCompletedMilestones => _completedMilestoneIds.length;

  /// Cached job recommendations from the latest query.
  List<JobListingItem> get latestJobRecommendations =>
      List.unmodifiable(_latestJobRecommendations);

  /// Latest generated career roadmap, if any.
  CareerRoadmapResult? get latestRoadmap => _latestRoadmap;

  /// Chronological interview answer evaluation history, newest first.
  List<InterviewHistoryEntry> get interviewHistory =>
      List.unmodifiable(_interviewHistory);

  /// Average score across all evaluated interview answers, or 0 if empty.
  int get averageInterviewScore {
    if (_interviewHistory.isEmpty) return 0;
    final total = _interviewHistory.fold<int>(0, (sum, e) => sum + e.score);
    return (total / _interviewHistory.length).round();
  }

  void addInterviewHistory(InterviewHistoryEntry entry) {
    _interviewHistory.insert(0, entry);
    notifyListeners();
  }

  /// Saved Resume Builder versions (kept separate from uploaded resumes).
  List<ResumeDocumentVersion> get resumeVersions =>
      List.unmodifiable(_resumeVersions);

  void saveResumeVersion(ResumeDocumentVersion version, {bool notify = true}) {
    final idx = _resumeVersions.indexWhere((v) => v.id == version.id);
    final updated = version.copyWith(updatedAt: DateTime.now());
    if (idx >= 0) {
      _resumeVersions[idx] = updated;
    } else {
      _resumeVersions.insert(0, updated);
    }
    if (notify) {
      notifyListeners();
    }
  }

  void deleteResumeVersion(String id) {
    _resumeVersions.removeWhere((v) => v.id == id);
    notifyListeners();
  }

  bool isMilestoneCompleted(String milestoneId) =>
      _completedMilestoneIds.contains(milestoneId);

  void toggleMilestone(String milestoneId, {bool? completed}) {
    final shouldComplete = completed ?? !_completedMilestoneIds.contains(milestoneId);
    if (shouldComplete) {
      _completedMilestoneIds.add(milestoneId);
    } else {
      _completedMilestoneIds.remove(milestoneId);
    }
    notifyListeners();
  }

  int completedCountFor(CareerRoadmapResult roadmap) {
    return roadmap.milestones
        .where((m) => _completedMilestoneIds.contains(m.id))
        .length;
  }

  double progressFor(CareerRoadmapResult roadmap) {
    if (roadmap.milestones.isEmpty) return 0;
    return completedCountFor(roadmap) / roadmap.milestones.length;
  }

  void saveJobRecommendations(List<JobListingItem> jobs) {
    _latestJobRecommendations = List<JobListingItem>.from(jobs);
    notifyListeners();
  }

  void saveLatestRoadmap(CareerRoadmapResult roadmap) {
    _latestRoadmap = roadmap;
    notifyListeners();
  }

  /// Records a new resume analysis result.
  void addAnalysis(ResumeAnalysisResult result) {
    _history.insert(0, result);
    notifyListeners();
  }

  /// Saves accepted resume improvements into the active session.
  void saveImprovedResume({
    required String updatedText,
    ParsedResumeData? updatedParsed,
  }) {
    _savedImprovedText = updatedText;
    _savedImprovedParsed = updatedParsed;
    _lastImprovedSavedAt = DateTime.now();

    if (_history.isNotEmpty) {
      final latest = _history.first;
      _history[0] = ResumeAnalysisResult(
        fileName: latest.fileName,
        extractedText: updatedText,
        matchedSkills: latest.matchedSkills,
        missingSkills: latest.missingSkills,
        companyMatches: latest.companyMatches,
        analyzedAt: latest.analyzedAt,
        parsedResume: updatedParsed ?? latest.parsedResume,
        aiAnalysis: latest.aiAnalysis,
        aiErrorMessage: latest.aiErrorMessage,
      );
    }
    notifyListeners();
  }

  /// Clears stored session state (e.g., on sign out).
  void clear() {
    if (_history.isEmpty &&
        _savedImprovedText == null &&
        _completedMilestoneIds.isEmpty &&
        _interviewHistory.isEmpty &&
        _resumeVersions.isEmpty &&
        _latestJobRecommendations.isEmpty &&
        _latestRoadmap == null) {
      return;
    }
    _history.clear();
    _completedMilestoneIds.clear();
    _interviewHistory.clear();
    _resumeVersions.clear();
    _latestJobRecommendations = [];
    _latestRoadmap = null;
    _savedImprovedText = null;
    _savedImprovedParsed = null;
    _lastImprovedSavedAt = null;
    notifyListeners();
  }
}
