import 'dart:typed_data';

import 'package:career_assistant/services/ai_service.dart';
import 'package:career_assistant/services/pdf_extraction_service.dart';
import 'package:career_assistant/services/resume_parser_service.dart';
import 'package:career_assistant/services/storage_service.dart';
import 'package:career_assistant/screens/upload_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

Future<Uint8List> _createSamplePdfBytes(List<String> pageTexts) async {
  final doc = PdfDocument();
  final font = PdfStandardFont(PdfFontFamily.helvetica, 11);
  for (final pageText in pageTexts) {
    final page = doc.pages.add();
    page.graphics.drawString(
      pageText,
      font,
      bounds: Rect.fromLTWH(
        0,
        0,
        page.getClientSize().width,
        page.getClientSize().height,
      ),
    );
  }
  final bytes = Uint8List.fromList(await doc.save());
  doc.dispose();
  return bytes;
}

void main() {
  group('PdfExtractionService validation and Syncfusion extraction', () {
    final service = PdfExtractionService();

    test('rejects non-PDF file extension', () async {
      await expectLater(
        service.extractFromBytes(
          fileName: 'resume.docx',
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
        throwsA(
          isA<PdfValidationException>().having(
            (e) => e.type,
            'type',
            PdfValidationErrorType.invalidExtension,
          ),
        ),
      );
    });

    test('rejects empty 0-byte file', () async {
      await expectLater(
        service.extractFromBytes(
          fileName: 'empty.pdf',
          bytes: Uint8List(0),
        ),
        throwsA(
          isA<PdfValidationException>().having(
            (e) => e.type,
            'type',
            PdfValidationErrorType.emptyFile,
          ),
        ),
      );
    });

    test('rejects oversized PDF file', () async {
      await expectLater(
        service.extractFromBytes(
          fileName: 'huge.pdf',
          bytes: Uint8List(1024),
          maxBytes: 512,
        ),
        throwsA(
          isA<PdfValidationException>().having(
            (e) => e.type,
            'type',
            PdfValidationErrorType.fileTooLarge,
          ),
        ),
      );
    });

    test('rejects corrupted PDF bytes', () async {
      await expectLater(
        service.extractFromBytes(
          fileName: 'broken.pdf',
          bytes: Uint8List.fromList([10, 20, 30, 40]),
        ),
        throwsA(
          isA<PdfValidationException>().having(
            (e) => e.type,
            'type',
            PdfValidationErrorType.corruptedOrUnreadable,
          ),
        ),
      );
    });

    test('detects scanned/image-only PDF without selectable text', () async {
      final blankPdf = await _createSamplePdfBytes(['']);

      await expectLater(
        service.extractFromBytes(
          fileName: 'scanned_resume.pdf',
          bytes: blankPdf,
        ),
        throwsA(
          isA<PdfValidationException>().having(
            (e) => e.type,
            'type',
            PdfValidationErrorType.scannedPdfRequiresOcr,
          ),
        ),
      );
    });

    test('extracts text across all pages of a multi-page Syncfusion PDF',
        () async {
      final pdfBytes = await _createSamplePdfBytes([
        'Priya Sharma\npriya.sharma@example.com | +91 9876543210\n'
            'Skills\nPython, Flutter, API',
        'Experience\nSoftware Engineer at Acme Corp\n'
            'Education\nB.Tech Computer Science',
      ]);

      final result = await service.extractFromBytes(
        fileName: 'priya_resume.pdf',
        bytes: pdfBytes,
      );

      expect(result.fileInfo.fileName, 'priya_resume.pdf');
      expect(result.fileInfo.pageCount, 2);
      expect(result.fileInfo.sizeBytes, pdfBytes.length);
      expect(result.extractedText, contains('Priya Sharma'));
      expect(result.extractedText, contains('Software Engineer at Acme Corp'));
      expect(result.extractedText, contains('B.Tech Computer Science'));
    });
  });

  group('ResumeParserService', () {
    test('extracts all structured resume fields', () {
      const sampleText = '''
Aarav Mehta
aarav.mehta@example.com | +91 98765 43210

Education
- B.Tech in Computer Science, NIT Surathkal (2021 - 2025)

Skills
Python, Flutter, SQL, REST API, React

Projects
- Career Assistant App: Built resume parser with Flutter and Dart

Experience
- Junior Backend Developer at FinTech Labs (2025 - Present)

Internships
- Software Engineering Intern at CloudScale (Summer 2024)

Certifications
- AWS Certified Cloud Practitioner
- Google Associate Android Developer
''';

      final parsed = ResumeParserService.parse(sampleText);

      expect(parsed.name, 'Aarav Mehta');
      expect(parsed.email, 'aarav.mehta@example.com');
      expect(parsed.phone, '+91 98765 43210');
      expect(
        parsed.education,
        contains('B.Tech in Computer Science, NIT Surathkal (2021 - 2025)'),
      );
      expect(
        parsed.skills.map((s) => s.toLowerCase()),
        containsAll(['python', 'flutter', 'sql', 'react', 'api']),
      );
      expect(
        parsed.projects,
        contains('Career Assistant App: Built resume parser with Flutter and Dart'),
      );
      expect(
        parsed.experience,
        contains('Junior Backend Developer at FinTech Labs (2025 - Present)'),
      );
      expect(
        parsed.internships,
        contains('Software Engineering Intern at CloudScale (Summer 2024)'),
      );
      expect(
        parsed.certifications,
        containsAll([
          'AWS Certified Cloud Practitioner',
          'Google Associate Android Developer',
        ]),
      );
    });
  });

  group('UploadScreen integration', () {
    testWidgets('shows scanned PDF OCR error message', (tester) async {
      final scannedBytes = await _createSamplePdfBytes(['']);

      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => StorageService(),
          child: MaterialApp(
            home: UploadScreen(
              pickPdfOverride: () async =>
                  (name: 'scan.pdf', bytes: scannedBytes),
            ),
          ),
        ),
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Upload PDF'));
      await tester.pumpAndSettle();

      expect(find.textContaining('OCR is not supported yet'), findsOneWidget);
    });

    testWidgets(
        'extracts multi-page PDF, allows editing details, and continues to ResultScreen',
        (tester) async {
      final pdfBytes = await _createSamplePdfBytes([
        'Rohan Verma\nrohan@example.com\n9876543210\n'
            'Skills\nPython, API\n'
            'Education\nB.Tech Computer Science',
        'Projects\nResume Matcher\n'
            'Experience\nBackend Developer\n'
            'Internships\nSummer Intern\n'
            'Certifications\nGoogle Cloud Basics',
      ]);

      final storage = StorageService();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: storage,
          child: MaterialApp(
            home: UploadScreen(
              pickPdfOverride: () async =>
                  (name: 'rohan_cv.pdf', bytes: pdfBytes),
            ),
          ),
        ),
      );

      await tester.tap(find.widgetWithText(ElevatedButton, 'Upload PDF'));
      await tester.pumpAndSettle();

      expect(find.textContaining('rohan_cv.pdf'), findsOneWidget);
      expect(find.textContaining('2 pages'), findsOneWidget);
      expect(find.text('Rohan Verma'), findsOneWidget);
      expect(find.text('rohan@example.com'), findsOneWidget);

      // Edit extracted details to add SQL skill
      await tester.tap(find.text('Edit Details'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Skills (comma-separated)'),
        'Python, API, SQL',
      );
      await tester.ensureVisible(find.text('Save Corrections'));
      await tester.tap(find.text('Save Corrections'));
      await tester.pumpAndSettle();

      // Dismiss the confirmation SnackBar before tapping the bottom CTA button.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      // Continue to Analysis and verify ResultScreen receives updated match
      final continueBtn = find.widgetWithText(
        ElevatedButton,
        'Continue to Analysis',
      );
      await tester.ensureVisible(continueBtn);
      await tester.tap(continueBtn);
      await tester.pumpAndSettle();

      expect(find.text('Analysis Results'), findsOneWidget);
      expect(find.text('Google'), findsOneWidget);
      expect(find.text('100%'), findsWidgets);
      expect(storage.analyses.length, 1);

      // Verify preserved AIService text output remains intact
      final legacySummary = await AIService.analyzeWithCompanies('Python API SQL');
      expect(legacySummary, contains('Google → 100%'));
    });
  });
}
