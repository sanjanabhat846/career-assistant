import 'dart:typed_data';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

/// Exception thrown on Firebase Storage / Cloud History operations.
class CloudStorageException implements Exception {
  final String code;
  final String message;

  const CloudStorageException(this.code, this.message);

  @override
  String toString() => message;
}

/// Abstraction over binary resume PDF storage scoped strictly by `uid`.
abstract class ResumeBlobStorage {
  Future<String> uploadResumePdf({
    required String uid,
    required String resumeId,
    required String fileName,
    required Uint8List bytes,
  });

  Future<Uint8List> downloadResumePdf({
    required String uid,
    required String storagePath,
  });

  Future<void> deleteResumePdf({
    required String uid,
    required String storagePath,
  });
}

/// Production [ResumeBlobStorage] backed by `firebase_storage`.
class FirebaseResumeBlobStorage implements ResumeBlobStorage {
  static const int maxBytes = 10 * 1024 * 1024;
  final FirebaseStorage? _injectedStorage;

  FirebaseResumeBlobStorage({FirebaseStorage? storage})
      : _injectedStorage = storage;

  FirebaseStorage get _storage {
    if (_injectedStorage != null) return _injectedStorage!;
    if (Firebase.apps.isEmpty) {
      throw const CloudStorageException(
        'firebase-not-initialized',
        'Firebase is not initialized. Configure Firebase before accessing storage.',
      );
    }
    return FirebaseStorage.instance;
  }

  String _safeFileName(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return cleaned.isEmpty ? 'resume.pdf' : cleaned;
  }

  void _assertOwnershipPath(String uid, String storagePath) {
    if (uid.trim().isEmpty || !storagePath.startsWith('users/$uid/resumes/')) {
      throw const CloudStorageException(
        'permission-denied',
        'Access denied: storage path does not belong to the authenticated user.',
      );
    }
  }

  @override
  Future<String> uploadResumePdf({
    required String uid,
    required String resumeId,
    required String fileName,
    required Uint8List bytes,
  }) async {
    if (uid.trim().isEmpty) {
      throw const CloudStorageException(
        'unauthenticated',
        'Sign in to upload resumes to cloud storage.',
      );
    }
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const CloudStorageException(
        'invalid-file-size',
        'Resume PDF must be between 1 byte and 10 MB.',
      );
    }

    final path = 'users/$uid/resumes/$resumeId/${_safeFileName(fileName)}';
    try {
      final ref = _storage.ref(path);
      await ref.putData(
        bytes,
        SettableMetadata(contentType: 'application/pdf'),
      );
      return path;
    } on FirebaseException catch (e) {
      throw _mapStorageError(e, fallback: 'Failed to upload resume PDF.');
    }
  }

  @override
  Future<Uint8List> downloadResumePdf({
    required String uid,
    required String storagePath,
  }) async {
    _assertOwnershipPath(uid, storagePath);
    try {
      final data = await _storage.ref(storagePath).getData(maxBytes);
      if (data == null || data.isEmpty) {
        throw const CloudStorageException(
          'object-not-found',
          'Stored resume PDF is empty or missing.',
        );
      }
      return data;
    } on FirebaseException catch (e) {
      throw _mapStorageError(e, fallback: 'Failed to download resume PDF.');
    }
  }

  @override
  Future<void> deleteResumePdf({
    required String uid,
    required String storagePath,
  }) async {
    _assertOwnershipPath(uid, storagePath);
    try {
      await _storage.ref(storagePath).delete();
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return;
      throw _mapStorageError(e, fallback: 'Failed to delete stored PDF.');
    }
  }

  CloudStorageException _mapStorageError(
    FirebaseException e, {
    required String fallback,
  }) {
    switch (e.code) {
      case 'unauthorized':
      case 'permission-denied':
        return CloudStorageException(
          e.code,
          'You do not have permission to access this cloud storage file.',
        );
      case 'unauthenticated':
        return CloudStorageException(
          e.code,
          'Please sign in again to access cloud storage.',
        );
      case 'object-not-found':
        return CloudStorageException(
          e.code,
          'The requested resume file was not found in cloud storage.',
        );
      case 'quota-exceeded':
        return CloudStorageException(
          e.code,
          'Firebase Storage quota exceeded.',
        );
      case 'retry-limit-exceeded':
      case 'unavailable':
        return CloudStorageException(
          e.code,
          'Network error communicating with Firebase Storage. Please retry.',
        );
      default:
        return CloudStorageException(
          e.code,
          e.message?.isNotEmpty == true ? e.message! : fallback,
        );
    }
  }
}
