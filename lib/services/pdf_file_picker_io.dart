import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

Future<({String name, Uint8List? bytes})?> pickPdfFileImpl() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['pdf'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;

  final file = result.files.single;
  var bytes = file.bytes;
  if ((bytes == null || bytes.isEmpty) &&
      file.path != null &&
      file.path!.trim().isNotEmpty) {
    final diskFile = File(file.path!);
    if (await diskFile.exists()) {
      bytes = await diskFile.readAsBytes();
    }
  }
  return (name: file.name, bytes: bytes);
}
