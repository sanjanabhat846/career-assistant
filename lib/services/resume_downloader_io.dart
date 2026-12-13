import 'dart:io';
import 'dart:typed_data';

Future<String> saveResumePdfImpl({
  required String fileName,
  required Uint8List bytes,
}) async {
  final safeName = fileName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  final home = Platform.environment['USERPROFILE'] ??
      Platform.environment['HOME'] ??
      '';
  Directory targetDir;
  if (home.isNotEmpty) {
    final downloads = Directory('$home${Platform.pathSeparator}Downloads');
    targetDir = await downloads.exists() ? downloads : Directory.systemTemp;
  } else {
    targetDir = Directory.systemTemp;
  }

  final file = File('${targetDir.path}${Platform.pathSeparator}$safeName');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
