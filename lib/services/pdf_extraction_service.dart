import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../models/parsed_resume.dart';

/// Categories of PDF validation and extraction failures.
enum PdfValidationErrorType {
  invalidExtension,
  emptyFile,
  fileTooLarge,
  scannedPdfRequiresOcr,
  corruptedOrUnreadable,
}

/// Exception thrown when a PDF resume fails validation or text extraction.
class PdfValidationException implements Exception {
  final PdfValidationErrorType type;
  final String message;

  const PdfValidationException(this.type, this.message);

  @override
  String toString() => message;
}

/// Output of a successful PDF text extraction.
class PdfExtractionResult {
  final ResumeFileInfo fileInfo;
  final String extractedText;

  const PdfExtractionResult({
    required this.fileInfo,
    required this.extractedText,
  });
}

/// Validates PDF resume files and extracts text across all pages via Syncfusion.
class PdfExtractionService {
  /// Default maximum allowed resume file size (10 MB).
  static const int maxFileSizeBytes = 10 * 1024 * 1024;

  /// Minimum non-whitespace character count to distinguish text PDFs from
  /// scanned image-only PDFs.
  static const int minReadableCharacters = 15;

  /// Validates file extension, non-empty content, and maximum size.
  void validateFile({
    required String fileName,
    required Uint8List? bytes,
    int maxBytes = maxFileSizeBytes,
  }) {
    final lowerName = fileName.trim().toLowerCase();
    if (!lowerName.endsWith('.pdf')) {
      throw const PdfValidationException(
        PdfValidationErrorType.invalidExtension,
        'Unsupported file type. Please select a valid .pdf file.',
      );
    }

    if (bytes == null || bytes.isEmpty) {
      throw const PdfValidationException(
        PdfValidationErrorType.emptyFile,
        'The selected PDF file is empty (0 bytes). Please choose another file.',
      );
    }

    if (bytes.length > maxBytes) {
      final maxMb = (maxBytes / (1024 * 1024)).toStringAsFixed(0);
      throw PdfValidationException(
        PdfValidationErrorType.fileTooLarge,
        'File exceeds the $maxMb MB limit. Please upload a smaller PDF resume.',
      );
    }
  }

  /// Validates [bytes] and extracts text from every page of the PDF.
  ///
  /// Throws [PdfValidationException] if the file is invalid, corrupted, or
  /// appears to be a scanned/image-only PDF requiring OCR.
  Future<PdfExtractionResult> extractFromBytes({
    required String fileName,
    required Uint8List? bytes,
    int maxBytes = maxFileSizeBytes,
  }) async {
    validateFile(fileName: fileName, bytes: bytes, maxBytes: maxBytes);

    final PdfDocument doc;
    try {
      doc = PdfDocument(inputBytes: bytes!);
    } catch (_) {
      throw const PdfValidationException(
        PdfValidationErrorType.corruptedOrUnreadable,
        'Could not open this PDF. The file may be corrupted or password-protected.',
      );
    }

    final buffer = StringBuffer();
    final int pageCount;
    try {
      pageCount = doc.pages.count;
      final extractor = PdfTextExtractor(doc);
      for (int i = 0; i < pageCount; i++) {
        final pageText = extractor.extractText(startPageIndex: i).trim();
        if (pageText.isNotEmpty) {
          if (buffer.isNotEmpty) buffer.writeln();
          buffer.writeln(pageText);
        }
      }
    } catch (_) {
      throw const PdfValidationException(
        PdfValidationErrorType.corruptedOrUnreadable,
        'Failed to extract text from the PDF pages.',
      );
    } finally {
      doc.dispose();
    }

    final extracted = buffer.toString().trim();
    final nonWhitespaceCount = extracted.replaceAll(RegExp(r'\s+'), '').length;
    final hasAlphanumeric = RegExp(r'[A-Za-z0-9]').hasMatch(extracted);

    if (nonWhitespaceCount < minReadableCharacters || !hasAlphanumeric) {
      throw PdfValidationException(
        PdfValidationErrorType.scannedPdfRequiresOcr,
        'This PDF appears to be a scanned or image-only document '
        '($pageCount ${pageCount == 1 ? 'page' : 'pages'}, no selectable text found). '
        'OCR is not supported yet — please upload a text-based PDF exported from Word, Google Docs, or LaTeX.',
      );
    }

    return PdfExtractionResult(
      fileInfo: ResumeFileInfo(
        fileName: fileName,
        sizeBytes: bytes.length,
        pageCount: pageCount,
        characterCount: extracted.length,
      ),
      extractedText: extracted,
    );
  }
}
