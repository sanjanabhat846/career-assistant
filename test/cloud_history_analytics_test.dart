import 'dart:typed_data';

import 'package:career_assistant/models/cloud_history.dart';
import 'package:career_assistant/models/parsed_resume.dart';
import 'package:career_assistant/models/resume_analysis.dart';
import 'package:career_assistant/models/resume_builder.dart';
import 'package:career_assistant/repositories/cloud_resume_repository.dart';
import 'package:career_assistant/screens/history_analytics_screen.dart';
import 'package:career_assistant/services/cloud_history_firestore_service.dart';
import 'package:career_assistant/services/firebase_storage_service.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class InMemoryBlobStorage implements ResumeBlobStorage {
  final Map<String, Uint8List> files = {};
  bool failNextUpload = false;
  bool failNextDownload = false;

  @override
  Future<String> uploadResumePdf({
    required String uid,
    required String resumeId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (failNextUpload) {
      throw const CloudStorageException('permission-denied', 'Upload denied.');
    }
    final path = 'users/$uid/resumes/$resumeId/$fileName';
    files[path] = bytes;
    return path;
  }

  @override
  Future<Uint8List> downloadResumePdf({
    required String uid,
    required String storagePath,
  }) async {
    if (failNextDownload) {
      throw const CloudStorageException('object-not-found', 'File missing.');
    }
    if (!storagePath.startsWith('users/$uid/')) {
      throw const CloudStorageException('permission-denied', 'Access denied.');
    }
    final data = files[storagePath];
    if (data == null) {
      throw const CloudStorageException('object-not-found', 'Not found.');
    }
    return data;
  }

  @override
  Future<void> deleteResumePdf({
    required String uid,
    required String storagePath,
  }) async {
    if (!storagePath.startsWith('users/$uid/')) {
      throw const CloudStorageException('permission-denied', 'Access denied.');
    }
    files.remove(storagePath);
  }
}

class InMemoryCloudHistoryDataSource implements CloudHistoryDataSource {
  final Map<String, List<StoredResumeRecord>> resumesByUser = {};
  final Map<String, List<StoredAnalysisReport>> reportsByUser = {};
  final Map<String, List<ResumeDocumentVersion>> versionsByUser = {};
  final Map<String, List<ActivityLogEntry>> activityByUser = {};

  @override
  Future<void> saveResumeRecord(String uid, StoredResumeRecord record) async {
    if (record.uid != uid) {
      throw const CloudStorageException('permission-denied', 'Cross-user write blocked.');
    }
    final list = resumesByUser.putIfAbsent(uid, () => []);
    list.removeWhere((r) => r.id == record.id);
    list.insert(0, record);
  }

  @override
  Future<List<StoredResumeRecord>> listResumes(String uid) async =>
      List<StoredResumeRecord>.from(resumesByUser[uid] ?? const []);

  @override
  Future<void> deleteResumeAndReports(String uid, String resumeId) async {
    resumesByUser[uid]?.removeWhere((r) => r.id == resumeId);
    reportsByUser[uid]?.removeWhere((rep) => rep.resumeId == resumeId);
  }

  @override
  Future<void> saveAnalysisReport(
      String uid, StoredAnalysisReport report) async {
    if (report.uid != uid) {
      throw const CloudStorageException('permission-denied', 'Cross-user write blocked.');
    }
    final list = reportsByUser.putIfAbsent(uid, () => []);
    list.removeWhere((r) => r.id == report.id);
    list.insert(0, report);
  }

  @override
  Future<List<StoredAnalysisReport>> listAnalysisReports(String uid) async =>
      List<StoredAnalysisReport>.from(reportsByUser[uid] ?? const []);

  @override
  Future<void> saveResumeVersion(
      String uid, ResumeDocumentVersion version) async {
    final list = versionsByUser.putIfAbsent(uid, () => []);
    list.removeWhere((v) => v.id == version.id);
    list.insert(0, version);
  }

  @override
  Future<List<ResumeDocumentVersion>> listResumeVersions(String uid) async =>
      List<ResumeDocumentVersion>.from(versionsByUser[uid] ?? const []);

  @override
  Future<void> deleteResumeVersion(String uid, String versionId) async {
    versionsByUser[uid]?.removeWhere((v) => v.id == versionId);
  }

  @override
  Future<void> addActivity(String uid, ActivityLogEntry entry) async {
    if (entry.uid != uid) {
      throw const CloudStorageException('permission-denied', 'Cross-user write blocked.');
    }
    activityByUser.putIfAbsent(uid, () => []).insert(0, entry);
  }

  @override
  Future<List<ActivityLogEntry>> listActivity(String uid) async =>
      List<ActivityLogEntry>.from(activityByUser[uid] ?? const []);
}

void main() {
  group('CloudResumeRepository security, storage, and analytics', () {
    test('stores PDF & report scoped to user, enforces ownership, and handles errors',
        () async {
      final blob = InMemoryBlobStorage();
      final ds = InMemoryCloudHistoryDataSource();
      final repo = CloudResumeRepository(
        firebaseConfigured: true,
        blobStorage: blob,
        dataSource: ds,
      );

      await repo.syncForUser('user_a');

      final ok = await repo.saveUploadedResumeAndAnalysis(
        fileInfo: const ResumeFileInfo(
          fileName: 'alex_v1.pdf',
          sizeBytes: 1200,
          pageCount: 1,
          characterCount: 400,
        ),
        pdfBytes: Uint8List.fromList([1, 2, 3, 4]),
        analysisResult: ResumeAnalysisResult(
          fileName: 'alex_v1.pdf',
          extractedText: 'Python API',
          matchedSkills: const ['python', 'api'],
          missingSkills: const ['sql'],
          companyMatches: const [
            CompanyMatch(
              companyName: 'Google',
              requiredSkills: ['python', 'api', 'sql'],
              matchedSkills: ['python', 'api'],
              missingSkills: ['sql'],
              matchPercentage: 67,
            ),
          ],
          analyzedAt: DateTime(2026, 1, 1),
        ),
        parsedResume: const ParsedResumeData(
          name: 'Alex',
          skills: ['python', 'api'],
        ),
      );

      expect(ok, isTrue);
      expect(repo.totalResumes, 1);
      expect(repo.totalAnalyses, 1);
      expect(repo.bestOverallScore, 67);
      expect(blob.files.keys.single, startsWith('users/user_a/resumes/'));

      // Cross-user download/delete attempt is strictly rejected
      final foreignRecord = StoredResumeRecord(
        id: 'res_other',
        uid: 'user_b',
        fileName: 'secret.pdf',
        storagePath: 'users/user_b/resumes/res_other/secret.pdf',
        sizeBytes: 100,
        pageCount: 1,
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      await expectLater(
        repo.downloadResumePdf(foreignRecord),
        throwsA(
          isA<CloudStorageException>()
              .having((e) => e.code, 'code', 'permission-denied'),
        ),
      );
      expect(await repo.deleteResumeAndReports(foreignRecord), isFalse);

      // Upload error handling
      blob.failNextUpload = true;
      final failed = await repo.saveUploadedResumeAndAnalysis(
        fileInfo: const ResumeFileInfo(
          fileName: 'fail.pdf',
          sizeBytes: 10,
          pageCount: 1,
          characterCount: 20,
        ),
        pdfBytes: Uint8List.fromList([5, 6]),
        analysisResult: ResumeAnalysisResult(
          fileName: 'fail.pdf',
          extractedText: 'Python',
          matchedSkills: const ['python'],
          missingSkills: const [],
          companyMatches: const [],
          analyzedAt: DateTime(2026, 1, 2),
        ),
      );
      expect(failed, isFalse);
      expect(repo.errorMessage, contains('Upload denied'));

      // Cascading delete removes storage PDF, Firestore resume, and reports
      final owned = repo.resumes.single;
      expect(await repo.deleteResumeAndReports(owned), isTrue);
      expect(repo.resumes, isEmpty);
      expect(repo.reports, isEmpty);
      expect(blob.files, isEmpty);
    });
  });

  group('HistoryAnalyticsScreen UI', () {
    testWidgets(
        'renders analytics, score comparison delta, download, and cascading delete',
        (tester) async {
      final blob = InMemoryBlobStorage();
      final ds = InMemoryCloudHistoryDataSource();

      final r1 = StoredResumeRecord(
        id: 'res_1',
        uid: 'user_a',
        fileName: 'resume_v1.pdf',
        storagePath: 'users/user_a/resumes/res_1/resume_v1.pdf',
        sizeBytes: 2048,
        pageCount: 1,
        skills: const ['python', 'api'],
        createdAt: DateTime(2026, 1, 1),
        updatedAt: DateTime(2026, 1, 1),
      );
      final r2 = StoredResumeRecord(
        id: 'res_2',
        uid: 'user_a',
        fileName: 'resume_v2.pdf',
        storagePath: 'users/user_a/resumes/res_2/resume_v2.pdf',
        sizeBytes: 3072,
        pageCount: 1,
        skills: const ['python', 'api', 'sql'],
        createdAt: DateTime(2026, 1, 2),
        updatedAt: DateTime(2026, 1, 2),
      );
      blob.files[r1.storagePath] = Uint8List.fromList([1, 2, 3]);
      blob.files[r2.storagePath] = Uint8List.fromList([4, 5, 6]);
      await ds.saveResumeRecord('user_a', r1);
      await ds.saveResumeRecord('user_a', r2);

      await ds.saveAnalysisReport(
        'user_a',
        StoredAnalysisReport(
          id: 'rep_1',
          uid: 'user_a',
          resumeId: 'res_1',
          fileName: 'resume_v1.pdf',
          overallScore: 65,
          atsScore: 60,
          topCompanyName: 'Google',
          topCompanyScore: 67,
          matchedSkills: const ['python', 'api'],
          analyzedAt: DateTime(2026, 1, 1),
        ),
      );
      await ds.saveAnalysisReport(
        'user_a',
        StoredAnalysisReport(
          id: 'rep_2',
          uid: 'user_a',
          resumeId: 'res_2',
          fileName: 'resume_v2.pdf',
          overallScore: 88,
          atsScore: 84,
          topCompanyName: 'Google',
          topCompanyScore: 100,
          matchedSkills: const ['python', 'api', 'sql'],
          analyzedAt: DateTime(2026, 1, 2),
        ),
      );
      await ds.addActivity(
        'user_a',
        ActivityLogEntry(
          id: 'act_1',
          uid: 'user_a',
          action: 'uploaded_and_analyzed',
          title: 'Analyzed resume_v2.pdf',
          subtitle: 'Overall: 88% • ATS: 84%',
          timestamp: DateTime(2026, 1, 2),
        ),
      );

      final repo = CloudResumeRepository(
        firebaseConfigured: true,
        blobStorage: blob,
        dataSource: ds,
      );
      await repo.syncForUser('user_a');

      String? downloadedName;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: repo),
            ChangeNotifierProvider(create: (_) => StorageService()),
          ],
          child: MaterialApp(
            home: HistoryAnalyticsScreen(
              downloadOverride: (name, bytes) async {
                downloadedName = name;
                return name;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Progress Analytics'), findsOneWidget);
      expect(find.text('88%'), findsWidgets);
      expect(find.text('Compare Old vs New Resume Scores'), findsOneWidget);
      expect(find.textContaining('+23 pts'), findsOneWidget);
      expect(find.textContaining('+24 pts'), findsOneWidget);
      expect(find.text('Newly Added Skills: sql'), findsOneWidget);
      expect(find.text('Analyzed resume_v2.pdf'), findsOneWidget);

      // Download stored PDF
      final downloadBtns = find.byTooltip('Download stored PDF');
      await tester.ensureVisible(downloadBtns.first);
      await tester.tap(downloadBtns.first);
      await tester.pumpAndSettle();
      expect(downloadedName, isNotNull);

      // Delete first stored resume and its linked report
      final deleteBtns = find.byTooltip('Delete resume and reports');
      await tester.ensureVisible(deleteBtns.first);
      await tester.tap(deleteBtns.first);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
      await tester.pumpAndSettle();

      expect(repo.resumes.length, 1);
      expect(repo.reports.length, 1);
    });
  });
}
