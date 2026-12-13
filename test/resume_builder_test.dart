import 'dart:typed_data';

import 'package:career_assistant/models/parsed_resume.dart';
import 'package:career_assistant/models/resume_analysis.dart';
import 'package:career_assistant/models/resume_builder.dart';
import 'package:career_assistant/screens/resume_builder_screen.dart';
import 'package:career_assistant/services/resume_pdf_exporter.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

ResumeDocumentVersion _sampleVersion({
  ResumeTemplateId templateId = ResumeTemplateId.modern,
  List<ResumeSectionType>? order,
}) {
  return ResumeDocumentVersion(
    id: 'ver_test_1',
    versionName: 'Flutter Dev Resume',
    targetRole: 'Flutter Developer',
    templateId: templateId,
    fullName: 'Priya Sharma',
    email: 'priya@example.com',
    phone: '+91 9876543210',
    location: 'Bengaluru, India',
    summary: 'Cross-platform Flutter engineer building responsive mobile and web apps.',
    skills: const ['Flutter', 'Dart', 'Provider', 'REST API'],
    education: const ['B.Tech Computer Science, 2025'],
    experience: const ['Software Intern at CloudScale (Built Flutter modules)'],
    projects: const ['Career Assistant App - PDF parser & ATS analyzer'],
    certifications: const ['Google Associate Android Developer'],
    sectionOrder: order ??
        const [
          ResumeSectionType.education,
          ResumeSectionType.skills,
          ResumeSectionType.experience,
          ResumeSectionType.projects,
          ResumeSectionType.certifications,
        ],
    updatedAt: DateTime(2026, 1, 1),
  );
}

String _extractAllText(Uint8List pdfBytes) {
  final doc = PdfDocument(inputBytes: pdfBytes);
  final buf = StringBuffer();
  try {
    final extractor = PdfTextExtractor(doc);
    for (int i = 0; i < doc.pages.count; i++) {
      buf.writeln(extractor.extractText(startPageIndex: i));
    }
  } finally {
    doc.dispose();
  }
  return buf.toString();
}

void main() {
  group('ResumePdfExporter A4 generation and formatting', () {
    final exporter = ResumePdfExporter();

    test('exports valid A4 PDF across all 3 templates', () async {
      for (final template in ResumeTemplateId.values) {
        final bytes = await exporter.generateA4Pdf(
          _sampleVersion(templateId: template),
        );
        expect(bytes.length, greaterThan(500));

        final doc = PdfDocument(inputBytes: bytes);
        try {
          expect(doc.pages.count, greaterThanOrEqualTo(1));
          final size = doc.pages[0].size;
          // Standard A4 size in PDF points: 595 x 842
          expect(size.width, closeTo(595, 2));
          expect(size.height, closeTo(842, 2));
        } finally {
          doc.dispose();
        }

        final extracted = _extractAllText(bytes);
        expect(extracted, contains('Priya Sharma'));
        expect(extracted, contains('Flutter Developer'));
        expect(extracted, contains('Career Assistant App'));
      }
    });

    test('preserves reordered sections in generated PDF text order', () async {
      final bytes = await exporter.generateA4Pdf(
        _sampleVersion(
          templateId: ResumeTemplateId.minimalist,
          order: const [
            ResumeSectionType.projects,
            ResumeSectionType.skills,
            ResumeSectionType.education,
            ResumeSectionType.experience,
            ResumeSectionType.certifications,
          ],
        ),
      );

      final text = _extractAllText(bytes);
      final projectsIdx = text.indexOf('Projects');
      final skillsIdx = text.indexOf('Skills');
      final educationIdx = text.indexOf('Education');
      expect(projectsIdx, greaterThan(-1));
      expect(skillsIdx, greaterThan(projectsIdx));
      expect(educationIdx, greaterThan(skillsIdx));
    });

    test('paginates long content cleanly across multiple A4 pages', () async {
      final longProjects = List<String>.generate(
        28,
        (i) => 'Project $i: Built scalable distributed backend service with automated tests and documentation.',
      );
      final bytes = await exporter.generateA4Pdf(
        _sampleVersion().copyWith(projects: longProjects),
      );
      final doc = PdfDocument(inputBytes: bytes);
      try {
        expect(doc.pages.count, greaterThan(1));
      } finally {
        doc.dispose();
      }
    });

    test('StorageService never overwrites original uploaded resume when saving builder versions',
        () {
      final storage = StorageService();
      storage.addAnalysis(
        ResumeAnalysisResult(
          fileName: 'original_uploaded.pdf',
          extractedText: 'Original PDF content stays untouched',
          matchedSkills: const ['python'],
          missingSkills: const ['sql'],
          companyMatches: const [],
          analyzedAt: DateTime(2026, 1, 1),
          parsedResume: const ParsedResumeData(
            name: 'Original Candidate',
            rawText: 'Original PDF content stays untouched',
          ),
        ),
      );

      final v1 = _sampleVersion(templateId: ResumeTemplateId.classic);
      final v2 = _sampleVersion(templateId: ResumeTemplateId.modern).copyWith(
        id: 'ver_test_2',
        versionName: 'AI Engineer Version',
        targetRole: 'AI Engineer',
      );
      storage.saveResumeVersion(v1);
      storage.saveResumeVersion(v2);

      expect(storage.resumeVersions.length, 2);
      expect(storage.latestAnalysis?.fileName, 'original_uploaded.pdf');
      expect(
        storage.latestAnalysis?.extractedText,
        'Original PDF content stays untouched',
      );
    });
  });

  group('ResumeBuilderScreen UI & PDF Download', () {
    testWidgets(
        'edits fields, switches template, reorders sections, creates version, and exports A4 PDF',
        (tester) async {
      final storage = StorageService();
      String? downloadedFileName;
      Uint8List? downloadedBytes;

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: storage,
          child: MaterialApp(
            home: ResumeBuilderScreen(
              downloadOverride: (fileName, bytes) async {
                downloadedFileName = fileName;
                downloadedBytes = bytes;
                return fileName;
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Edit candidate name and verify it saves
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Full Name'),
        'Aarav Mehta',
      );
      await tester.pumpAndSettle();

      // Switch template to Classic
      await tester.tap(find.text('Classic'));
      await tester.pumpAndSettle();

      // Reorder Education down (moves below Skills)
      final moveEduDown = find.byTooltip('Move Education down');
      await tester.ensureVisible(moveEduDown);
      await tester.tap(moveEduDown);
      await tester.pumpAndSettle();

      // Create a second version
      await tester.tap(find.text('New Version'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Version Name'),
        'Backend Role Resume',
      );
      await tester.tap(find.widgetWithText(ElevatedButton, 'Create'));
      await tester.pumpAndSettle();
      expect(storage.resumeVersions.length, 2);

      // Export & Download A4 PDF
      final downloadBtn = find.widgetWithText(ElevatedButton, 'Download A4 PDF');
      await tester.ensureVisible(downloadBtn);
      await tester.tap(downloadBtn);
      await tester.pumpAndSettle();

      expect(downloadedFileName, endsWith('_a4.pdf'));
      expect(downloadedBytes, isNotNull);
      expect(_extractAllText(downloadedBytes!), contains('Aarav Mehta'));
    });
  });
}
