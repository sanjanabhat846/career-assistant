import 'dart:convert';
import 'dart:typed_data';

import 'package:career_assistant/models/ai_resume_analysis.dart';
import 'package:career_assistant/models/resume_analysis.dart';
import 'package:career_assistant/screens/result_screen.dart';
import 'package:career_assistant/screens/upload_screen.dart';
import 'package:career_assistant/services/backend_analyzer_service.dart';
import 'package:career_assistant/services/backend_client_resolver.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

Map<String, dynamic> _sampleAiJson() => {
      'overall_score': 86,
      'ats_score': 81,
      'ats_breakdown': {
        'section_completeness': 85,
        'keyword_relevance': 82,
        'job_description_alignment': 79,
        'readability': 88,
        'formatting_compatibility': 80,
        'skills_relevance': 84,
      },
      'section_feedback': {
        'education': 'B.Tech Computer Science is clearly presented.',
        'skills': 'Strong Python, API, and SQL coverage.',
        'experience': 'Backend Developer role listed; add measurable metrics.',
        'projects': 'Resume Matcher project demonstrates practical impact.',
        'certifications': 'Google Cloud Basics certification included.',
      },
      'strengths': ['Well-organized technical skills and education sections.'],
      'weaknesses': ['Experience section needs quantified metrics.'],
      'missing_sections': ['Summary'],
      'grammar_and_writing_suggestions': [
        'Use stronger action verbs in project bullets.',
      ],
      'formatting_and_readability_issues': [
        'Ensure consistent date alignment across roles.',
      ],
      'actionable_suggestions': [
        'Add latency or scale metrics to Backend Developer experience.',
      ],
      'matched_keywords': ['python', 'api', 'sql'],
      'missing_keywords': ['docker'],
      'provider': 'openai',
      'model': 'gpt-4o-mini',
      'disclaimer':
          'Analysis is grounded strictly in the provided resume text.',
    };

Future<Uint8List> _buildPdf(String text) async {
  final doc = PdfDocument();
  final page = doc.pages.add();
  page.graphics.drawString(
    text,
    PdfStandardFont(PdfFontFamily.helvetica, 11),
    bounds: Rect.fromLTWH(
      0,
      0,
      page.getClientSize().width,
      page.getClientSize().height,
    ),
  );
  final bytes = Uint8List.fromList(await doc.save());
  doc.dispose();
  return bytes;
}

void main() {
  group('AiResumeAnalysis & BackendAnalyzerService', () {
    test('parses valid backend JSON payload', () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/v1/analyze-resume');
        final sent = jsonDecode(request.body) as Map<String, dynamic>;
        expect(sent['job_description'], 'Python FastAPI SQL developer');
        return http.Response(jsonEncode(_sampleAiJson()), 200);
      });

      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      final analysis = await service.analyzeResume(
        resumeText: 'Priya Sharma\nSkills: Python, API, SQL',
        fileName: 'priya.pdf',
        jobDescription: 'Python FastAPI SQL developer',
      );

      expect(analysis.overallScore, 86);
      expect(analysis.atsScore, 81);
      expect(analysis.atsBreakdown.jobDescriptionAlignment, 79);
      expect(analysis.strengths.first, contains('Well-organized'));
      expect(analysis.missingSections, ['Summary']);
    });

    test('surfaces 503 unconfigured LLM error without faking results', () async {
      final client = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'code': 'llm_not_configured',
            'detail': 'External LLM API key is not configured.',
          }),
          503,
        );
      });

      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      await expectLater(
        service.analyzeResume(resumeText: 'Valid length resume text for test'),
        throwsA(
          isA<BackendAnalyzerException>()
              .having((e) => e.statusCode, 'statusCode', 503)
              .having((e) => e.code, 'code', 'llm_not_configured'),
        ),
      );
    });

    test('rejects out-of-range scores in AiResumeAnalysis.fromJson', () {
      final invalid = _sampleAiJson();
      invalid['overall_score'] = 150;
      expect(
        () => AiResumeAnalysis.fromJson(invalid),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Flutter UploadScreen -> BackendAnalyzerService -> ResultScreen', () {
    testWidgets('displays full AI & ATS compatibility results on ResultScreen',
        (tester) async {
      final pdfBytes = await _buildPdf(
        'Rohan Verma\nrohan@example.com\n9876543210\n'
        'Skills\nPython, API, SQL\n'
        'Education\nB.Tech Computer Science\n'
        'Experience\nBackend Developer\n'
        'Projects\nResume Matcher\n'
        'Certifications\nGoogle Cloud Basics',
      );

      final client = MockClient((request) async {
        return http.Response(jsonEncode(_sampleAiJson()), 200);
      });

      final analyzerService = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => StorageService(),
          child: MaterialApp(
            home: UploadScreen(
              pickPdfOverride: () async =>
                  (name: 'rohan_cv.pdf', bytes: pdfBytes),
              analyzerService: analyzerService,
            ),
          ),
        ),
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Upload PDF'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Job Description'),
        'Looking for Python SQL API developer',
      );

      final continueBtn = find.widgetWithText(
        ElevatedButton,
        'Continue to Analysis',
      );
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      expect(find.text('Analysis Results'), findsOneWidget);
      expect(find.text('Overall Resume Quality'), findsOneWidget);
      expect(find.text('86 / 100'), findsOneWidget);
      expect(find.text('ATS Compatibility'), findsOneWidget);
      expect(find.text('81 / 100'), findsOneWidget);
      expect(find.text('ATS Compatibility Breakdown'), findsOneWidget);
      expect(find.text('Job-Description Alignment'), findsOneWidget);
      expect(find.text('Section-by-Section Analysis'), findsOneWidget);
      expect(find.text('Grammar & Writing Improvements'), findsOneWidget);
      expect(find.text('Formatting & Readability Issues'), findsOneWidget);
      expect(find.text('Actionable Improvement Suggestions'), findsOneWidget);
    });

    testWidgets(
        'shows transparent AI error banner when backend is unavailable without faking AI scores',
        (tester) async {
      final result = ResumeAnalysisResult(
        fileName: 'alex.pdf',
        extractedText: 'Python API SQL',
        matchedSkills: const ['python', 'api', 'sql'],
        missingSkills: const [],
        companyMatches: const [
          CompanyMatch(
            companyName: 'Google',
            requiredSkills: ['python', 'api', 'sql'],
            matchedSkills: ['python', 'api', 'sql'],
            missingSkills: [],
            matchPercentage: 100,
          ),
        ],
        analyzedAt: DateTime(2026, 1, 1),
        aiErrorMessage: 'External LLM API key is not configured.',
      );

      await tester.pumpWidget(MaterialApp(home: ResultScreen(result: result)));

      expect(
        find.textContaining('External LLM API key is not configured.'),
        findsOneWidget,
      );
      expect(find.text('Overall Resume Quality'), findsNothing);
      expect(find.text('Google'), findsOneWidget);
    });

    testWidgets(
        'BackendAnalyzerService attaches Firebase Bearer token and X-User-Id headers',
        (tester) async {
      String? capturedAuth;
      String? capturedUid;

      final client = MockClient((request) async {
        capturedAuth = request.headers['Authorization'];
        capturedUid = request.headers['X-User-Id'];
        return http.Response(jsonEncode(_sampleAiJson()), 200);
      });

      final service = BackendAnalyzerService(
        baseUrl: 'http://localhost:8000',
        client: client,
        idTokenProvider: () async => 'firebase-id-token-123',
        userIdProvider: () => 'uid_user_1',
      );

      late BackendAnalyzerService resolved;
      await tester.pumpWidget(
        Provider<BackendAnalyzerService>.value(
          value: service,
          child: Builder(
            builder: (ctx) {
              resolved = resolveBackendAnalyzerService(ctx, null);
              return const SizedBox.shrink();
            },
          ),
        ),
      );

      await resolved.analyzeResume(
        resumeText: 'Alex Rivera Python FastAPI SQL experience',
      );

      expect(capturedAuth, 'Bearer firebase-id-token-123');
      expect(capturedUid, 'uid_user_1');
    });
  });
}
