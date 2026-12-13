import 'package:flutter/foundation.dart';
import '../models/cloud_history.dart';
import '../models/parsed_resume.dart';
import '../models/resume_analysis.dart';
import '../models/resume_builder.dart';
import '../services/cloud_history_firestore_service.dart';
import '../services/firebase_storage_service.dart';

/// User-scoped repository managing Firebase Storage PDFs, structured resume
/// records, analysis reports, version sync, recent activity, and analytics.
class CloudResumeRepository extends ChangeNotifier {
  final ResumeBlobStorage? _blobStorage;
  final CloudHistoryDataSource? _dataSource;
  final bool _firebaseConfigured;

  String? _activeUid;
  bool _isLoading = false;
  String? _errorMessage;

  List<StoredResumeRecord> _resumes = [];
  List<StoredAnalysisReport> _reports = [];
  List<ResumeDocumentVersion> _versions = [];
  List<ActivityLogEntry> _activities = [];

  CloudResumeRepository({
    required bool firebaseConfigured,
    ResumeBlobStorage? blobStorage,
    CloudHistoryDataSource? dataSource,
  })  : _firebaseConfigured = firebaseConfigured,
        _blobStorage = blobStorage,
        _dataSource = dataSource;

  bool get isCloudEnabled => _firebaseConfigured && _activeUid != null;
  String? get activeUid => _activeUid;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<StoredResumeRecord> get resumes => List.unmodifiable(_resumes);
  List<StoredAnalysisReport> get reports => List.unmodifiable(_reports);
  List<ResumeDocumentVersion> get versions => List.unmodifiable(_versions);
  List<ActivityLogEntry> get activities => List.unmodifiable(_activities);

  ResumeBlobStorage get _storage =>
      _blobStorage ?? FirebaseResumeBlobStorage();
  CloudHistoryDataSource get _firestore =>
      _dataSource ?? FirestoreCloudHistoryDataSource();

  // Analytics summary metrics
  int get totalResumes => _resumes.length;
  int get totalAnalyses => _reports.length;

  int get bestOverallScore => _reports.isEmpty
      ? 0
      : _reports.map((r) => r.overallScore).reduce((a, b) => a > b ? a : b);

  int get latestOverallScore =>
      _reports.isEmpty ? 0 : _reports.first.overallScore;

  int get averageAtsScore {
    if (_reports.isEmpty) return 0;
    final total = _reports.fold<int>(0, (sum, r) => sum + r.atsScore);
    return (total / _reports.length).round();
  }

  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    notifyListeners();
  }

  /// Syncs cloud records when the authenticated user changes.
  Future<void> syncForUser(String? uid) async {
    if (uid == _activeUid && uid != null && _resumes.isNotEmpty) return;
    _activeUid = uid;
    _errorMessage = null;

    if (uid == null) {
      _resumes = [];
      _reports = [];
      _versions = [];
      _activities = [];
      notifyListeners();
      return;
    }

    if (!_firebaseConfigured) {
      notifyListeners();
      return;
    }

    await refreshHistory();
  }

  Future<void> refreshHistory() async {
    final uid = _activeUid;
    if (uid == null || !_firebaseConfigured) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _firestore.listResumes(uid),
        _firestore.listAnalysisReports(uid),
        _firestore.listResumeVersions(uid),
        _firestore.listActivity(uid),
      ]);
      _resumes = results[0] as List<StoredResumeRecord>;
      _reports = results[1] as List<StoredAnalysisReport>;
      _versions = results[2] as List<ResumeDocumentVersion>;
      _activities = results[3] as List<ActivityLogEntry>;
    } on CloudStorageException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      _errorMessage = 'Failed to load cloud history: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Securely uploads PDF bytes to Firebase Storage and stores structured resume
  /// metadata + analysis report in Firestore under `users/{uid}`.
  Future<bool> saveUploadedResumeAndAnalysis({
    required ResumeFileInfo fileInfo,
    required Uint8List pdfBytes,
    required ResumeAnalysisResult analysisResult,
    ParsedResumeData? parsedResume,
  }) async {
    final uid = _activeUid;
    if (uid == null || !_firebaseConfigured) return false;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final resumeId = 'res_$nowMs';
    final reportId = 'rep_$nowMs';

    _errorMessage = null;
    try {
      final storagePath = await _storage.uploadResumePdf(
        uid: uid,
        resumeId: resumeId,
        fileName: fileInfo.fileName,
        bytes: pdfBytes,
      );

      final resumeRecord = StoredResumeRecord.fromUpload(
        id: resumeId,
        uid: uid,
        fileInfo: fileInfo,
        storagePath: storagePath,
        parsed: parsedResume ?? analysisResult.parsedResume,
      );
      await _firestore.saveResumeRecord(uid, resumeRecord);

      final report = StoredAnalysisReport.fromAnalysis(
        id: reportId,
        uid: uid,
        resumeId: resumeId,
        result: analysisResult,
      );
      await _firestore.saveAnalysisReport(uid, report);

      final activity = ActivityLogEntry(
        id: 'act_$nowMs',
        uid: uid,
        action: 'uploaded_and_analyzed',
        title: 'Analyzed ${fileInfo.fileName}',
        subtitle:
            'Overall: ${report.overallScore}% • ATS: ${report.atsScore}%',
        timestamp: DateTime.now().toUtc(),
      );
      await _firestore.addActivity(uid, activity);

      _resumes = [resumeRecord, ..._resumes];
      _reports = [report, ..._reports];
      _activities = [activity, ..._activities];
      notifyListeners();
      return true;
    } on CloudStorageException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _errorMessage = 'Cloud upload failed: $e';
      notifyListeners();
      return false;
    }
  }

  /// Downloads a stored PDF only if it belongs to the active authenticated user.
  Future<Uint8List> downloadResumePdf(StoredResumeRecord record) async {
    final uid = _activeUid;
    if (uid == null || uid != record.uid) {
      throw const CloudStorageException(
        'permission-denied',
        'Access denied: you can only download your own resumes.',
      );
    }
    return _storage.downloadResumePdf(
      uid: uid,
      storagePath: record.storagePath,
    );
  }

  /// Deletes a stored resume PDF, Firestore resume record, and all associated
  /// analysis reports.
  Future<bool> deleteResumeAndReports(StoredResumeRecord record) async {
    final uid = _activeUid;
    if (uid == null || uid != record.uid) {
      _errorMessage = 'Access denied: cannot delete another user\'s resume.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _storage.deleteResumePdf(
        uid: uid,
        storagePath: record.storagePath,
      );
      await _firestore.deleteResumeAndReports(uid, record.id);

      final activity = ActivityLogEntry(
        id: 'act_del_${DateTime.now().millisecondsSinceEpoch}',
        uid: uid,
        action: 'deleted_resume',
        title: 'Deleted ${record.fileName}',
        subtitle: 'Removed PDF and associated analysis reports',
        timestamp: DateTime.now().toUtc(),
      );
      await _firestore.addActivity(uid, activity);

      _resumes = _resumes.where((r) => r.id != record.id).toList();
      _reports = _reports.where((rep) => rep.resumeId != record.id).toList();
      _activities = [activity, ..._activities];
      return true;
    } on CloudStorageException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to delete resume: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> saveBuilderVersion(ResumeDocumentVersion version) async {
    final uid = _activeUid;
    if (uid == null || !_firebaseConfigured) return false;

    try {
      await _firestore.saveResumeVersion(uid, version);
      final activity = ActivityLogEntry(
        id: 'act_ver_${DateTime.now().millisecondsSinceEpoch}',
        uid: uid,
        action: 'saved_version',
        title: 'Saved "${version.versionName}"',
        subtitle: '${version.targetRole} (${version.templateId.label})',
        timestamp: DateTime.now().toUtc(),
      );
      await _firestore.addActivity(uid, activity);

      final idx = _versions.indexWhere((v) => v.id == version.id);
      if (idx >= 0) {
        _versions = [..._versions]..[idx] = version;
      } else {
        _versions = [version, ..._versions];
      }
      _activities = [activity, ..._activities];
      notifyListeners();
      return true;
    } on CloudStorageException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteBuilderVersion(String versionId) async {
    final uid = _activeUid;
    if (uid == null || !_firebaseConfigured) return false;

    try {
      await _firestore.deleteResumeVersion(uid, versionId);
      _versions = _versions.where((v) => v.id != versionId).toList();
      notifyListeners();
      return true;
    } on CloudStorageException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }
}
