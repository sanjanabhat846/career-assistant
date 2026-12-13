import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Lightweight representation of an authenticated Firebase user.
class AuthUserSnapshot {
  final String uid;
  final String email;
  final String? displayName;
  final bool emailVerified;

  const AuthUserSnapshot({
    required this.uid,
    required this.email,
    this.displayName,
    required this.emailVerified,
  });

  factory AuthUserSnapshot.fromFirebaseUser(User user) {
    return AuthUserSnapshot(
      uid: user.uid,
      email: user.email ?? '',
      displayName: user.displayName,
      emailVerified: user.emailVerified,
    );
  }
}

/// Domain exception for authentication failures with user-friendly messages.
class AuthException implements Exception {
  final String code;
  final String message;

  const AuthException(this.code, this.message);

  @override
  String toString() => message;
}

/// Abstraction over Firebase Authentication operations.
abstract class AuthService {
  Stream<AuthUserSnapshot?> authStateChanges();
  AuthUserSnapshot? get currentUser;

  Future<AuthUserSnapshot> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  });

  Future<AuthUserSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  });

  Future<void> sendPasswordResetEmail(String email);
  Future<void> sendEmailVerification();
  Future<AuthUserSnapshot?> reloadCurrentUser();
  Future<String?> getIdToken();
  Future<void> signOut();
}

/// Production [AuthService] backed by `firebase_auth`.
class FirebaseAuthService implements AuthService {
  final FirebaseAuth? _injectedAuth;

  FirebaseAuthService({FirebaseAuth? auth}) : _injectedAuth = auth;

  FirebaseAuth get _auth {
    if (_injectedAuth != null) return _injectedAuth!;
    if (Firebase.apps.isEmpty) {
      throw const AuthException(
        'firebase-not-initialized',
        'Firebase is not initialized. Configure Firebase before using authentication.',
      );
    }
    return FirebaseAuth.instance;
  }

  @override
  Stream<AuthUserSnapshot?> authStateChanges() {
    return _auth.authStateChanges().map(
          (user) => user == null ? null : AuthUserSnapshot.fromFirebaseUser(user),
        );
  }

  @override
  AuthUserSnapshot? get currentUser {
    final user = _auth.currentUser;
    return user == null ? null : AuthUserSnapshot.fromFirebaseUser(user);
  }

  @override
  Future<AuthUserSnapshot> signUpWithEmailAndPassword({
    required String email,
    required String password,
    String? displayName,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException(
          'null-user',
          'Account creation failed. Please try again.',
        );
      }
      if (displayName != null && displayName.trim().isNotEmpty) {
        await user.updateDisplayName(displayName.trim());
        await user.reload();
      }
      final refreshed = _auth.currentUser ?? user;
      return AuthUserSnapshot.fromFirebaseUser(refreshed);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw _mapUnknownAuthError(e);
    }
  }

  @override
  Future<AuthUserSnapshot> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException(
          'null-user',
          'Sign in failed. Please try again.',
        );
      }
      await user.reload();
      final refreshed = _auth.currentUser ?? user;
      return AuthUserSnapshot.fromFirebaseUser(refreshed);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw _mapUnknownAuthError(e);
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } catch (e) {
      throw _mapUnknownAuthError(e);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw const AuthException(
          'no-current-user',
          'No signed-in user found to verify.',
        );
      }
      await user.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } on AuthException {
      rethrow;
    } catch (e) {
      throw _mapUnknownAuthError(e);
    }
  }

  @override
  Future<AuthUserSnapshot?> reloadCurrentUser() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;
      await user.reload();
      final refreshed = _auth.currentUser;
      return refreshed == null
          ? null
          : AuthUserSnapshot.fromFirebaseUser(refreshed);
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    } catch (e) {
      throw _mapUnknownAuthError(e);
    }
  }

  @override
  Future<String?> getIdToken() async {
    try {
      return await _auth.currentUser?.getIdToken();
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } on FirebaseAuthException catch (e) {
      throw _mapFirebaseAuthException(e);
    }
  }

  AuthException _mapFirebaseAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return AuthException(e.code, 'Please enter a valid email address.');
      case 'user-disabled':
        return AuthException(
          e.code,
          'This account has been disabled. Contact support for help.',
        );
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return AuthException(
          e.code,
          'Invalid email or password. Please check your credentials.',
        );
      case 'email-already-in-use':
        return AuthException(
          e.code,
          'An account already exists with this email address.',
        );
      case 'weak-password':
        return AuthException(
          e.code,
          'Password is too weak. Use at least 6 characters.',
        );
      case 'operation-not-allowed':
        return AuthException(
          e.code,
          'Email/password sign-in is not enabled in your Firebase project.',
        );
      case 'too-many-requests':
        return AuthException(
          e.code,
          'Too many verification or sign-in requests from this device right now. '
          'Wait a few minutes before requesting another email, or check your inbox/spam for an existing verification link.',
        );
      case 'network-request-failed':
        return AuthException(
          e.code,
          'Network error. Check your internet connection and try again.',
        );
      case 'requires-recent-login':
        return AuthException(
          e.code,
          'Please sign in again before performing this action.',
        );
      default:
        return AuthException(
          e.code,
          e.message?.isNotEmpty == true
              ? e.message!
              : 'Authentication failed (${e.code}).',
        );
    }
  }

  /// Fallback mapper for Web/native errors not surfaced as [FirebaseAuthException].
  AuthException _mapUnknownAuthError(Object error) {
    final lower = error.toString().toLowerCase();
    if (lower.contains('too-many-requests')) {
      return const AuthException(
        'too-many-requests',
        'Too many verification or sign-in requests from this device right now. '
        'Wait a few minutes before requesting another email, or check your inbox/spam for an existing verification link.',
      );
    }
    if (lower.contains('invalid-credential') ||
        lower.contains('wrong-password') ||
        lower.contains('user-not-found')) {
      return const AuthException(
        'invalid-credential',
        'Invalid email or password. Please check your credentials.',
      );
    }
    if (lower.contains('email-already-in-use')) {
      return const AuthException(
        'email-already-in-use',
        'An account already exists with this email address.',
      );
    }
    if (lower.contains('network-request-failed')) {
      return const AuthException(
        'network-request-failed',
        'Network error. Check your internet connection and try again.',
      );
    }
    return AuthException('unknown-auth-error', error.toString());
  }
}
