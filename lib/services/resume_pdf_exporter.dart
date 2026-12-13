import 'dart:typed_data';
import 'dart:ui';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../models/resume_builder.dart';

/// Generates formatted, multi-page A4 PDF resumes using `syncfusion_flutter_pdf`.
class ResumePdfExporter {
  static const double _margin = 40;

  /// Exports [version] into an A4 PDF byte buffer preserving template styling
  /// and user-defined section ordering.
  Future<Uint8List> generateA4Pdf(ResumeDocumentVersion version) async {
    final document = PdfDocument();
    document.pageSettings.size = PdfPageSize.a4;
    document.pageSettings.margins.all = _margin;

    PdfPage page = document.pages.add();
    double y = 0;

    final accentColor = _pdfColorFor(version.templateId);
    final darkInk = PdfColor(15, 23, 42);
    final mutedInk = PdfColor(71, 85, 105);

    final nameFont = PdfStandardFont(
      PdfFontFamily.helvetica,
      version.templateId == ResumeTemplateId.minimalist ? 20 : 22,
      style: PdfFontStyle.bold,
    );
    final roleFont = PdfStandardFont(
      PdfFontFamily.helvetica,
      12,
      style: PdfFontStyle.bold,
    );
    final bodyFont = PdfStandardFont(PdfFontFamily.helvetica, 10.5);
    final sectionFont = PdfStandardFont(
      PdfFontFamily.helvetica,
      12.5,
      style: PdfFontStyle.bold,
    );
    final smallFont = PdfStandardFont(PdfFontFamily.helvetica, 9.5);

    final contentWidth = page.getClientSize().width;
    final displayName = _asciiSafe(
      version.fullName.trim().isEmpty ? 'Your Name' : version.fullName.trim(),
    );
    final contactParts = [
      if (version.email.trim().isNotEmpty) _asciiSafe(version.email.trim()),
      if (version.phone.trim().isNotEmpty) _asciiSafe(version.phone.trim()),
      if (version.location.trim().isNotEmpty) _asciiSafe(version.location.trim()),
    ];
    final contactLine = contactParts.join('  |  ');

    // Template-specific header
    if (version.templateId == ResumeTemplateId.modern) {
      const bannerHeight = 74.0;
      page.graphics.drawRectangle(
        brush: PdfSolidBrush(accentColor),
        bounds: Rect.fromLTWH(0, 0, contentWidth, bannerHeight),
      );
      page.graphics.drawString(
        displayName,
        nameFont,
        brush: PdfBrushes.white,
        bounds: Rect.fromLTWH(14, 12, contentWidth - 28, 28),
      );
      if (version.targetRole.trim().isNotEmpty) {
        page.graphics.drawString(
          _asciiSafe(version.targetRole.trim()),
          roleFont,
          brush: PdfBrushes.white,
          bounds: Rect.fromLTWH(14, 38, contentWidth - 28, 18),
        );
      }
      if (contactLine.isNotEmpty) {
        page.graphics.drawString(
          contactLine,
          smallFont,
          brush: PdfBrushes.white,
          bounds: Rect.fromLTWH(14, 54, contentWidth - 28, 16),
        );
      }
      y = bannerHeight + 16;
    } else {
      page.graphics.drawString(
        displayName,
        nameFont,
        brush: PdfSolidBrush(
          version.templateId == ResumeTemplateId.classic ? darkInk : accentColor,
        ),
        bounds: Rect.fromLTWH(0, y, contentWidth, 28),
      );
      y += 26;
      if (version.targetRole.trim().isNotEmpty) {
        page.graphics.drawString(
          _asciiSafe(version.targetRole.trim()),
          roleFont,
          brush: PdfSolidBrush(accentColor),
          bounds: Rect.fromLTWH(0, y, contentWidth, 18),
        );
        y += 18;
      }
      if (contactLine.isNotEmpty) {
        page.graphics.drawString(
          contactLine,
          smallFont,
          brush: PdfSolidBrush(mutedInk),
          bounds: Rect.fromLTWH(0, y, contentWidth, 16),
        );
        y += 18;
      }
      page.graphics.drawLine(
        PdfPen(accentColor, width: version.templateId == ResumeTemplateId.classic ? 1.5 : 0.8),
        Offset(0, y),
        Offset(contentWidth, y),
      );
      y += 14;
    }

    // Helper for paginated text flow
    void drawPaginatedText(
      String text, {
      required PdfFont font,
      required PdfColor color,
      double leftIndent = 0,
      double bottomGap = 6,
    }) {
      if (y > page.getClientSize().height - 30) {
        page = document.pages.add();
        y = 0;
      }
      final element = PdfTextElement(
        text: _asciiSafe(text),
        font: font,
        brush: PdfSolidBrush(color),
      );
      final layoutResult = element.draw(
        page: page,
        bounds: Rect.fromLTWH(
          leftIndent,
          y,
          contentWidth - leftIndent,
          page.getClientSize().height - y,
        ),
        format: PdfLayoutFormat(layoutType: PdfLayoutType.paginate),
      );
      if (layoutResult != null) {
        page = layoutResult.page;
        y = layoutResult.bounds.bottom + bottomGap;
      } else {
        y += 18;
      }
    }

    void drawSectionHeader(String title) {
      if (y > page.getClientSize().height - 55) {
        page = document.pages.add();
        y = 0;
      }
      y += 4;
      final heading = version.templateId == ResumeTemplateId.classic
          ? title.toUpperCase()
          : title;
      drawPaginatedText(
        heading,
        font: sectionFont,
        color: accentColor,
        bottomGap: 4,
      );
      if (version.templateId != ResumeTemplateId.minimalist) {
        page.graphics.drawLine(
          PdfPen(accentColor, width: 0.75),
          Offset(0, y),
          Offset(contentWidth, y),
        );
        y += 8;
      }
    }

    // Summary section
    if (version.summary.trim().isNotEmpty) {
      drawSectionHeader('Professional Summary');
      drawPaginatedText(
        version.summary.trim(),
        font: bodyFont,
        color: darkInk,
        bottomGap: 10,
      );
    }

    // Reorderable sections in exact user-chosen sequence
    for (final section in version.sectionOrder) {
      final items = version
          .itemsFor(section)
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      if (items.isEmpty) continue;

      drawSectionHeader(section.title);

      if (section == ResumeSectionType.skills) {
        drawPaginatedText(
          items.join('  •  '),
          font: bodyFont,
          color: darkInk,
          bottomGap: 10,
        );
      } else {
        for (final entry in items) {
          drawPaginatedText(
            '- $entry',
            font: bodyFont,
            color: darkInk,
            leftIndent: 6,
            bottomGap: 5,
          );
        }
        y += 6;
      }
    }

    final bytes = Uint8List.fromList(await document.save());
    document.dispose();
    return bytes;
  }

  PdfColor _pdfColorFor(ResumeTemplateId id) {
    return switch (id) {
      ResumeTemplateId.classic => PdfColor(30, 58, 138),
      ResumeTemplateId.modern => PdfColor(37, 99, 235),
      ResumeTemplateId.minimalist => PdfColor(124, 58, 237),
    };
  }

  /// Replaces smart punctuation unsupported by PDF Helvetica Type1 encoding.
  String _asciiSafe(String input) {
    return input
        .replaceAll('•', '*')
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('’', "'")
        .replaceAll('‘', "'")
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('→', '->');
  }
}
