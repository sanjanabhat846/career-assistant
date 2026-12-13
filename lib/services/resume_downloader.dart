import 'dart:typed_data';
import 'resume_downloader_stub.dart'
    if (dart.library.io) 'resume_downloader_io.dart'
    if (dart.library.html) 'resume_downloader_web.dart';

/// Downloads or saves exported PDF bytes for the current platform.
abstract class ResumeDownloader {
  static Future<String> savePdf({
    required String fileName,
    required Uint8List bytes,
  }) =>
      saveResumePdfImpl(fileName: fileName, bytes: bytes);
}
