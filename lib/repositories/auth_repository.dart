import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../firebase_options.dart';
import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/firebase_bootstrap.dart';
import '../services/firestore_profile_service.dart';

/// High-level session states used by [AuthGate].
enum AuthStatus {
  initializing,
  unconfigured,
  unauthenticated,
  emailVerificationRequired,
  authenticated,
}

/// Repository coordinating authentication and Firestore profile persistence.
abstract class AuthRepository {
  Stream<AuthUserSnapshot?> authStateChanges();
  AuthUserSnapshot? get currentUser;

  Future<UserProfile> signUp({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String country,
    required String degree,
  });

  Future<UserProfile?> signIn({
    required String email,
    required String password,
  });

  Future<void> sendPasswordResetEmail(String email);
  Future<void> sendEmailVerification();
  Future<AuthUserSnapshot?> reloadCurrentUser();
  Future<String?> getIdToken();
  Future<UserProfile?> loadUserProfile(AuthUserSnapshot user);
  Future<UserProfile> saveUserProfile(UserProfile profile);
  Future<void> signOut();
}

/// Firebase Auth + Cloud Firestore repository implementation.
class FirebaseAuthRepository implements AuthRepository {
  final AuthService _authService;
  final ProfileService _profileService;

  FirebaseAuthRepository({
    AuthService? authService,
    ProfileService? profileService,
  })  : _authService = authService ?? FirebaseAuthService(),
        _profileService = profileService ?? FirestoreProfileService();

  @override
  Stream<AuthUserSnapshot?> authStateChanges() =>
      _authService.authStateChanges();

  @override
  AuthUserSnapshot? get currentUser => _authService.currentUser;

  @override
  Future<UserProfile> signUp({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String country,
    required String degree,
  }) async {
    final user = await _authService.signUpWithEmailAndPassword(
      email: email,
      password: password,
      displayName: name,
    );

    final now = DateTime.now().toUtc();
    final profile = UserProfile(
      uid: user.uid,
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim(),
      country: country.trim(),
      degree: degree.trim(),
      emailVerified: user.emailVerified,
      createdAt: now,
      updatedAt: now,
    );

    await _profileService.saveProfile(profile);

    // Send verification email right after creating account & profile.
    // Ignore transient rate limits so the newly created user still reaches
    // the verification screen instead of getting stuck on Signup.
    try {
      await _authService.sendEmailVerification();
    } on AuthException catch (e) {
      if (e.code != 'too-many-requests') rethrow;
    }
    return profile;
  }

  @override
  Future<UserProfile?> signIn({
    required String email,
    required String password,
  }) async {
    final user = await _authService.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    return loadUserProfile(user);
  }

  @override
  Future<void> sendPasswordResetEmail(String email) =>
      _authService.sendPasswordResetEmail(email);

  @override
  Future<void> sendEmailVerification() =>
      _authService.sendEmailVerification();

  @override
  Future<AuthUserSnapshot?> reloadCurrentUser() =>
      _authService.reloadCurrentUser();

  @override
  Future<String?> getIdToken() => _authService.getIdToken();

  @override
  Future<UserProfile?> loadUserProfile(AuthUserSnapshot user) async {
    final existing = await _profileService.getProfile(user.uid);
    if (existing != null) {
      if (existing.emailVerified != user.emailVerified) {
        final synced = existing.copyWith(emailVerified: user.emailVerified);
        await _profileService.updateProfile(synced);
        return synced;
      }
      return existing;
    }

    // Backfill a minimal Firestore document if the Auth user predates Firestore.
    final now = DateTime.now().toUtc();
    final fallback = UserProfile(
      uid: user.uid,
      name: user.displayName ?? '',
      email: user.email,
      phone: '',
      country: '',
      degree: '',
      emailVerified: user.emailVerified,
      createdAt: now,
      updatedAt: now,
    );
    await _profileService.saveProfile(fallback);
    return fallback;
  }

  @override
  Future<UserProfile> saveUserProfile(UserProfile profile) async {
    final updated = profile.copyWith(updatedAt: DateTime.now().toUtc());
    await _profileService.updateProfile(updated);
    return updated;
  }

  @override
  Future<void> signOut() => _authService.signOut();
}

/// Application state provider for authentication and Firestore user profile.
class AuthProvider extends ChangeNotifier {
  final AuthRepository? _repository;
  final Future<FirebaseInitState> Function()? _retryInit;
  FirebaseInitState _firebaseState;
  StreamSubscription<AuthUserSnapshot?>? _authSubscription;

  AuthStatus _status = AuthStatus.initializing;
  AuthUserSnapshot? _authUser;
  UserProfile? _profile;
  bool _isLoading = false;
  bool _isProfileLoading = false;
  String? _errorMessage;
  String? _infoMessage;
  DateTime? _resendAvailableAt;

  AuthProvider({
    AuthRepository? repository,
    required FirebaseInitState firebaseState,
    Future<FirebaseInitState> Function()? retryInit,
  })  : _repository = repository,
        _firebaseState = firebaseState,
        _retryInit = retryInit {
    _initializeSession();
  }

  AuthStatus get status => _status;
  AuthUserSnapshot? get authUser => _authUser;
  UserProfile? get profile => _profile;
  bool get isFirebaseConfigured => _firebaseState.isConfigured;
  bool get isUnsupportedPlatform => _firebaseState.isUnsupportedPlatform;
  String? get firebaseConfigError => _firebaseState.errorMessage;
  bool get isLoading => _isLoading;
  bool get isProfileLoading => _isProfileLoading;
  String? get errorMessage => _errorMessage;
  String? get infoMessage => _infoMessage;
  int get resendCooldownSeconds {
    final until = _resendAvailableAt;
    if (until == null) return 0;
    final remaining = until.difference(DateTime.now()).inSeconds;
    return remaining > 0 ? remaining : 0;
  }

  Future<String?> getIdToken() async => _activeRepository?.getIdToken();

  AuthRepository? get _activeRepository {
    if (!_firebaseState.isConfigured) return null;
    if (_repository != null) return _repository;
    if (Firebase.apps.isEmpty) return null;
    return FirebaseAuthRepository();
  }

  void _initializeSession() {
    _authSubscription?.cancel();
    _authSubscription = null;

    final repo = _activeRepository;
    if (repo == null) {
      if (_firebaseState.isConfigured && Firebase.apps.isEmpty) {
        _firebaseState = const FirebaseInitState.unconfigured(
          FirebaseBootstrap.setupHelpMessage,
        );
      }
      _status = AuthStatus.unconfigured;
      _errorMessage = null;
      notifyListeners();
      return;
    }

    _authSubscription = repo.authStateChanges().listen(
      (user) async {
        await _handleAuthStateChanged(user);
      },
      onError: (Object error) {
        _status = AuthStatus.unauthenticated;
        _errorMessage = error.toString();
        notifyListeners();
      },
    );
  }

  /// Retries Firebase initialization safely when previously unconfigured.
  Future<bool> retryFirebaseInitialization() async {
    _setLoading(true);
    clearMessages();
    try {
      final result = await (_retryInit != null
          ? _retryInit!()
          : FirebaseBootstrap.initialize(
              currentPlatformOptions: () =>
                  DefaultFirebaseOptions.currentPlatform,
              forceRetry: true,
            ));
      _firebaseState = result;
      _initializeSession();
      return result.isConfigured;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> _handleAuthStateChanged(AuthUserSnapshot? user) async {
    _authUser = user;
    if (user == null) {
      _profile = null;
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    _status = user.emailVerified
        ? AuthStatus.authenticated
        : AuthStatus.emailVerificationRequired;
    notifyListeners();

    await _fetchProfileForUser(user);
  }

  Future<void> _fetchProfileForUser(AuthUserSnapshot user) async {
    final repo = _activeRepository;
    if (repo == null) return;
    _isProfileLoading = true;
    notifyListeners();
    try {
      _profile = await repo.loadUserProfile(user);
    } on ProfileServiceException catch (e) {
      _errorMessage = e.message;
    } catch (e) {
      final raw = e.toString().toLowerCase();
      if (raw.contains('permission-denied') ||
          raw.contains('insufficient permissions')) {
        _errorMessage =
            'Missing Firestore permissions for user profile. Deploy firebase/firestore.rules to your Firebase project and retry.';
      } else {
        _errorMessage = 'Could not load profile: $e';
      }
    } finally {
      _isProfileLoading = false;
      notifyListeners();
    }
  }

  void clearMessages() {
    if (_errorMessage == null && _infoMessage == null) return;
    _errorMessage = null;
    _infoMessage = null;
    notifyListeners();
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String country,
    required String degree,
  }) async {
    final repo = _activeRepository;
    if (repo == null) {
      _errorMessage =
          _firebaseState.errorMessage ?? FirebaseBootstrap.setupHelpMessage;
      notifyListeners();
      return false;
    }

    _setLoading(true);
    clearMessages();
    try {
      final createdProfile = await repo.signUp(
        name: name,
        email: email,
        password: password,
        phone: phone,
        country: country,
        degree: degree,
      );
      _profile = createdProfile;
      _authUser = repo.currentUser ??
          AuthUserSnapshot(
            uid: createdProfile.uid,
            email: createdProfile.email,
            displayName: createdProfile.name,
            emailVerified: createdProfile.emailVerified,
          );
      _status = (_authUser?.emailVerified ?? false)
          ? AuthStatus.authenticated
          : AuthStatus.emailVerificationRequired;
      _infoMessage =
          'Account created! A verification email has been sent to ${createdProfile.email}.';
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on ProfileServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Signup failed: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    final repo = _activeRepository;
    if (repo == null) {
      _errorMessage =
          _firebaseState.errorMessage ?? FirebaseBootstrap.setupHelpMessage;
      notifyListeners();
      return false;
    }

    _setLoading(true);
    clearMessages();
    try {
      final loaded = await repo.signIn(email: email, password: password);
      _profile = loaded;
      _authUser = repo.currentUser;
      if (_authUser != null) {
        _status = _authUser!.emailVerified
            ? AuthStatus.authenticated
            : AuthStatus.emailVerificationRequired;
      }
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on ProfileServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Login failed: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> sendPasswordReset(String email) async {
    final repo = _activeRepository;
    if (repo == null) {
      _errorMessage =
          _firebaseState.errorMessage ?? FirebaseBootstrap.setupHelpMessage;
      notifyListeners();
      return false;
    }

    _setLoading(true);
    clearMessages();
    try {
      await repo.sendPasswordResetEmail(email);
      _infoMessage =
          'Password reset link sent to ${email.trim()}. Check your inbox.';
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to send password reset email: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> resendVerificationEmail() async {
    final repo = _activeRepository;
    if (repo == null) return false;
    final cooldown = resendCooldownSeconds;
    if (cooldown > 0) {
      _infoMessage =
          'Please wait $cooldown seconds before requesting another verification email, or check your inbox/spam for the link already sent.';
      notifyListeners();
      return false;
    }

    _setLoading(true);
    clearMessages();
    try {
      final refreshed = await repo.reloadCurrentUser();
      if (refreshed != null && refreshed.emailVerified) {
        _authUser = refreshed;
        _status = AuthStatus.authenticated;
        _infoMessage = 'Email verified successfully!';
        return true;
      }

      await repo.sendEmailVerification();
      _startResendCooldown(60);
      _infoMessage =
          'Verification email resent to ${_authUser?.email ?? 'your email'}. Check your inbox and Spam folder.';
      return true;
    } on AuthException catch (e) {
      if (e.code == 'too-many-requests') {
        _startResendCooldown(120);
      }
      _errorMessage = e.message;
      return false;
    } catch (e) {
      final raw = e.toString().toLowerCase();
      if (raw.contains('too-many-requests')) {
        _startResendCooldown(120);
        _errorMessage =
            'Too many verification email requests from this device right now. '
            'Wait a few minutes and check your inbox/spam for an existing verification link.';
      } else {
        _errorMessage = 'Could not resend verification email: $e';
      }
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> refreshVerificationStatus() async {
    final repo = _activeRepository;
    if (repo == null) return false;

    _setLoading(true);
    clearMessages();
    try {
      final refreshed = await repo.reloadCurrentUser();
      _authUser = refreshed;
      if (refreshed != null && refreshed.emailVerified) {
        if (_profile != null) {
          _profile = await repo.saveUserProfile(
            _profile!.copyWith(emailVerified: true),
          );
        } else {
          await _fetchProfileForUser(refreshed);
        }
        _status = AuthStatus.authenticated;
        _infoMessage = 'Email verified successfully!';
        return true;
      }
      _infoMessage =
          'Email is not verified yet. Please click the link in your inbox.';
      return false;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } on ProfileServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Could not check verification status: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> updateProfile(UserProfile updatedProfile) async {
    final repo = _activeRepository;
    if (repo == null) {
      _errorMessage =
          _firebaseState.errorMessage ?? FirebaseBootstrap.setupHelpMessage;
      notifyListeners();
      return false;
    }

    _setLoading(true);
    clearMessages();
    try {
      final saved = await repo.saveUserProfile(updatedProfile);
      _profile = saved;
      _infoMessage = 'Profile saved to Cloud Firestore.';
      return true;
    } on ProfileServiceException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = 'Failed to update profile: $e';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> retryProfileLoad() async {
    final user = _authUser;
    if (user == null) return;
    clearMessages();
    await _fetchProfileForUser(user);
  }

  Future<void> signOut() async {
    final repo = _activeRepository;
    if (repo == null) return;

    _setLoading(true);
    clearMessages();
    try {
      await repo.signOut();
      _authUser = null;
      _profile = null;
      _status = AuthStatus.unauthenticated;
    } on AuthException catch (e) {
      _errorMessage = e.message;
    } finally {
      _setLoading(false);
    }
  }

  void _startResendCooldown(int seconds) {
    _resendAvailableAt = DateTime.now().add(Duration(seconds: seconds));
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
