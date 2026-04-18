import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import '../services/ai_service.dart';

class UploadScreen extends StatefulWidget {
  const UploadScreen({super.key});

  @override
  State<UploadScreen> createState() => _UploadScreenState();
}

class _UploadScreenState extends State<UploadScreen> {
  String fileName = "No file selected";
  String extractedText = "";

  Future<void> pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
      withData: true,
    );

    if (result != null) {
      Uint8List? bytes = result.files.single.bytes;

      setState(() {
        fileName = result.files.single.name;
      });

      if (bytes != null) {
        PdfDocument doc = PdfDocument(inputBytes: bytes);

        String text = "";

        for (int i = 0; i < doc.pages.count; i++) {
          text += PdfTextExtractor(doc)
              .extractText(startPageIndex: i);
        }

        doc.dispose();

        setState(() {
          extractedText = text;
        });
      }
    }
  }

  void analyze() async {
    if (extractedText.isEmpty) return;

    String result =
        await AIService.analyzeWithCompanies(extractedText);

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text("Result"),
        content: SingleChildScrollView(child: Text(result)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Upload Resume")),
      body: Column(
        children: [
          Text(fileName),

          ElevatedButton(
            onPressed: pickFile,
            child: const Text("Upload PDF"),
          ),

          ElevatedButton(
            onPressed: analyze,
            child: const Text("Analyze"),
          ),

          Expanded(
            child: SingleChildScrollView(
              child: Text(extractedText),
            ),
          )
        ],
      ),
    );
  }
}