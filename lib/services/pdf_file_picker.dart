import 'dart:typed_data';

import 'pdf_file_picker_stub.dart'
    if (dart.library.io) 'pdf_file_picker_io.dart'
    if (dart.library.js_interop) 'pdf_file_picker_web.dart';

/// Picked PDF payload `(name, bytes)`.
typedef PickedPdfPayload = ({String name, Uint8List? bytes});

/// Cross-platform PDF file picker that avoids detached-DOM races on Web and
/// supports disk fallback on mobile/desktop.
class PdfFilePicker {
  PdfFilePicker._();

  static Future<PickedPdfPayload?> pickPdf() => pickPdfFileImpl();
}
