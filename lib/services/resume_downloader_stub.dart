import 'dart:typed_data';

Future<String> saveResumePdfImpl({
  required String fileName,
  required Uint8List bytes,
}) async {
  return 'Prepared $fileName (${bytes.length} bytes)';
}
