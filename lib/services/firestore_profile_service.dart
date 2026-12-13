import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/user_profile.dart';

/// Domain exception for Cloud Firestore profile operations.
class ProfileServiceException implements Exception {
  final String code;
  final String message;

  const ProfileServiceException(this.code, this.message);

  @override
  String toString() => message;
}

/// Abstraction for storing and retrieving user profiles.
abstract class ProfileService {
  Future<void> saveProfile(UserProfile profile);
  Future<UserProfile?> getProfile(String uid);
  Future<void> updateProfile(UserProfile profile);
}

/// Cloud Firestore implementation storing profiles under `users/{uid}`.
class FirestoreProfileService implements ProfileService {
  final FirebaseFirestore? _injectedFirestore;

  FirestoreProfileService({FirebaseFirestore? firestore})
      : _injectedFirestore = firestore;

  FirebaseFirestore get _firestore {
    if (_injectedFirestore != null) return _injectedFirestore!;
    if (Firebase.apps.isEmpty) {
      throw const ProfileServiceException(
        'firebase-not-initialized',
        'Firebase is not initialized. Configure Firebase before accessing profiles.',
      );
    }
    return FirebaseFirestore.instance;
  }

  CollectionReference<Map<String, dynamic>> get _usersCollection =>
      _usersCollectionRef();

  CollectionReference<Map<String, dynamic>> _usersCollectionRef() =>
      _firestore.collection('users');

  @override
  Future<void> saveProfile(UserProfile profile) async {
    try {
      final now = DateTime.now().toUtc();
      final payload = profile
          .copyWith(
            createdAt: profile.createdAt ?? now,
            updatedAt: now,
          )
          .toMap();
      await _usersCollection
          .doc(profile.uid)
          .set(payload, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw ProfileServiceException(
        e.code,
        _mapFirestoreError(e, fallback: 'Failed to save user profile.'),
      );
    }
  }

  @override
  Future<UserProfile?> getProfile(String uid) async {
    try {
      final doc = await _usersCollection.doc(uid).get();
      if (!doc.exists || doc.data() == null) return null;
      return UserProfile.fromMap(doc.data()!, fallbackUid: uid);
    } on FirebaseException catch (e) {
      throw ProfileServiceException(
        e.code,
        _mapFirestoreError(e, fallback: 'Failed to load user profile.'),
      );
    }
  }

  @override
  Future<void> updateProfile(UserProfile profile) async {
    try {
      final payload = profile.copyWith(updatedAt: DateTime.now().toUtc()).toMap();
      await _usersCollection
          .doc(profile.uid)
          .set(payload, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw ProfileServiceException(
        e.code,
        _mapFirestoreError(e, fallback: 'Failed to update user profile.'),
      );
    }
  }

  String _mapFirestoreError(
    FirebaseException e, {
    required String fallback,
  }) {
    final code = e.code.toLowerCase();
    final msg = (e.message ?? '').toLowerCase();
    if (code.endsWith('permission-denied') || msg.contains('permission-denied')) {
      return 'Missing Firestore permissions for user profile. Deploy firebase/firestore.rules to your Firebase project and retry.';
    }
    if (code.endsWith('unavailable')) {
      return 'Firestore is temporarily unavailable. Check your connection and retry.';
    }
    return e.message?.isNotEmpty == true ? e.message! : fallback;
  }
}
