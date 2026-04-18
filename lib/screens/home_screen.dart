import 'package:flutter/material.dart';
import 'upload_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Career Assistant"),
      ),
      body: Center(
        child: ElevatedButton(
          child: const Text("Upload Resume"),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const UploadScreen(),
              ),
            );
          },
        ),
      ),
    );
  }
}