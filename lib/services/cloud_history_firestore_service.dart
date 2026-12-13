import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/cloud_history.dart';
import '../models/resume_builder.dart';
import 'firebase_storage_service.dart';

/// Abstraction for user-scoped Cloud Firestore resume, report, version, and
/// activity persistence.
abstract class CloudHistoryDataSource {
  Future<void> saveResumeRecord(String uid, StoredResumeRecord record);
  Future<List<StoredResumeRecord>> listResumes(String uid);
  Future<void> deleteResumeAndReports(String uid, String resumeId);

  Future<void> saveAnalysisReport(String uid, StoredAnalysisReport report);
  Future<List<StoredAnalysisReport>> listAnalysisReports(String uid);

  Future<void> saveResumeVersion(String uid, ResumeDocumentVersion version);
  Future<List<ResumeDocumentVersion>> listResumeVersions(String uid);
  Future<void> deleteResumeVersion(String uid, String versionId);

  Future<void> addActivity(String uid, ActivityLogEntry entry);
  Future<List<ActivityLogEntry>> listActivity(String uid);
}

/// Cloud Firestore implementation storing records strictly under `users/{uid}`.
class FirestoreCloudHistoryDataSource implements CloudHistoryDataSource {
  final FirebaseFirestore? _injectedFirestore;

  FirestoreCloudHistoryDataSource({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  FirebaseFirestore get _firestore {
    if (_injectedFirestore != null) return _injectedFirestore!;
    if (Firebase.apps.isEmpty) {
      throw const CloudStorageException(
        'firebase-not-initialized',
        'Firebase is not initialized. Configure Firebase before accessing cloud history.',
      );
    }
    return FirebaseFirestore.instance;
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  @override
  Future<void> saveResumeRecord(String uid, StoredResumeRecord record) async {
    _assertOwner(uid, record.uid);
    try {
      await _userDoc(uid)
          .collection('resumes')
          .doc(record.id)
          .set(record.toMap(), SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to save resume metadata.');
    }
  }

  @override
  Future<List<StoredResumeRecord>> listResumes(String uid) async {
    try {
      final snap = await _userDoc(uid)
          .collection('resumes')
          .orderBy('createdAt', descending: true)
          .get();
      return snap.docs
          .map((d) => StoredResumeRecord.fromMap(d.data()))
          .where((r) => r.uid == uid)
          .toList();
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to load stored resumes.');
    }
  }

  @override
  Future<void> deleteResumeAndReports(String uid, String resumeId) async {
    try {
      final batch = _firestore.batch();
      batch.delete(_userDoc(uid).collection('resumes').doc(resumeId));

      final linkedReports = await _userDoc(uid)
          .collection('analysis_reports')
          .where('resumeId', isEqualTo: resumeId)
          .get();
      for (final doc in linkedReports.docs) {
        batch.delete(doc.reference);
      }

      await batch.commit();
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to delete resume and analysis reports.');
    }
  }

  @override
  Future<void> saveAnalysisReport(
      String uid, StoredAnalysisReport report) async {
    _assertOwner(uid, report.uid);
    try {
      await _userDoc(uid)
          .collection('analysis_reports')
          .doc(report.id)
          .set(report.toMap(), SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to save analysis report.');
    }
  }

  @override
  Future<List<StoredAnalysisReport>> listAnalysisReports(String uid) async {
    try {
      final snap = await _userDoc(uid)
          .collection('analysis_reports')
          .orderBy('analyzedAt', descending: true)
          .get();
      return snap.docs
          .map((d) => StoredAnalysisReport.fromMap(d.data()))
          .where((r) => r.uid == uid)
          .toList();
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to load analysis reports.');
    }
  }

  @override
  Future<void> saveResumeVersion(
    String uid,
    ResumeDocumentVersion version,
  ) async {
    try {
      await _userDoc(uid).collection('resume_versions').doc(version.id).set({
        'id': version.id,
        'uid': uid,
        'versionName': version.versionName,
        'targetRole': version.targetRole,
        'templateId': version.templateId.name,
        'fullName': version.fullName,
        'email': version.email,
        'phone': version.phone,
        'location': version.location,
        'summary': version.summary,
        'skills': version.skills,
        'education': version.education,
        'experience': version.experience,
        'projects': version.projects,
        'certifications': version.certifications,
        'sectionOrder': version.sectionOrder.map((e) => e.name).toList(),
        'updatedAt': version.updatedAt.toUtc().toIso8601String(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to save resume version.');
    }
  }

  @override
  Future<List<ResumeDocumentVersion>> listResumeVersions(String uid) async {
    try {
      final snap = await _userDoc(uid)
          .collection('resume_versions')
          .orderBy('updatedAt', descending: true)
          .get();
      return snap.docs.map((doc) {
        final m = doc.data();
        final tplName = (m['templateId'] as String?) ?? 'modern';
        final tpl = ResumeTemplateId.values.firstWhere(
          (t) => t.name == tplName,
          orElse: () => ResumeTemplateId.modern,
        );
        final rawOrder = m['sectionOrder'];
        final order = rawOrder is List
            ? rawOrder
                .map(
                  (name) => ResumeSectionType.values.firstWhere(
                    (s) => s.name == name.toString(),
                    orElse: () => ResumeSectionType.education,
                  ),
                )
                .toList()
            : const [
                ResumeSectionType.education,
                ResumeSectionType.skills,
                ResumeSectionType.experience,
                ResumeSectionType.projects,
                ResumeSectionType.certifications,
              ];

        List<String> readStrings(String key) {
          final raw = m[key];
          if (raw is! List) return const [];
          return raw.map((e) => e.toString()).toList();
        }

        return ResumeDocumentVersion(
          id: (m['id'] as String?) ?? doc.id,
          versionName: (m['versionName'] as String?) ?? 'Untitled Version',
          targetRole: (m['targetRole'] as String?) ?? 'Software Developer',
          templateId: tpl,
          fullName: (m['fullName'] as String?) ?? '',
          email: (m['email'] as String?) ?? '',
          phone: (m['phone'] as String?) ?? '',
          location: (m['location'] as String?) ?? '',
          summary: (m['summary'] as String?) ?? '',
          skills: readStrings('skills'),
          education: readStrings('education'),
          experience: readStrings('experience'),
          projects: readStrings('projects'),
          certifications: readStrings('certifications'),
          sectionOrder: order,
          updatedAt: DateTime.tryParse((m['updatedAt'] as String?) ?? '') ??
              DateTime.now(),
        );
      }).toList();
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to load resume versions.');
    }
  }

  @override
  Future<void> deleteResumeVersion(String uid, String versionId) async {
    try {
      await _userDoc(uid)
          .collection('resume_versions')
          .doc(versionId)
          .delete();
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to delete resume version.');
    }
  }

  @override
  Future<void> addActivity(String uid, ActivityLogEntry entry) async {
    _assertOwner(uid, entry.uid);
    try {
      await _userDoc(uid)
          .collection('activity')
          .doc(entry.id)
          .set(entry.toMap());
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to log user activity.');
    }
  }

  @override
  Future<List<ActivityLogEntry>> listActivity(String uid) async {
    try {
      final snap = await _userDoc(uid)
          .collection('activity')
          .orderBy('timestamp', descending: true)
          .limit(30)
          .get();
      return snap.docs
          .map((d) => ActivityLogEntry.fromMap(d.data()))
          .where((a) => a.uid == uid)
          .toList();
    } on FirebaseException catch (e) {
      throw _mapError(e, 'Failed to load recent activity.');
    }
  }

  void _assertOwner(String uid, String recordUid) {
    if (uid.trim().isEmpty || uid != recordUid) {
      throw const CloudStorageException(
        'permission-denied',
        'Access denied: cannot modify another user\'s records.',
      );
    }
  }

  CloudStorageException _mapError(FirebaseException e, String fallback) {
    if (e.code == 'permission-denied') {
      return const CloudStorageException(
        'permission-denied',
        'Permission denied accessing Firestore user history.',
      );
    }
    return CloudStorageException(
      e.code,
      e.message?.isNotEmpty == true ? e.message! : fallback,
    );
  }
}
