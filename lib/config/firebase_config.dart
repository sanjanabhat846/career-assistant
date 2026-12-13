import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Environment-based Firebase configuration loader and platform capability check.
///
/// Credentials are NEVER hardcoded here. Supply values via `flutterfire configure`
/// (`lib/firebase_options.dart`) or `--dart-define` (see `FIREBASE_SETUP.md`).
class FirebaseConfig {
  FirebaseConfig._();

  static const String _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String _messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String _projectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _authDomain =
      String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const String _storageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const String _measurementId =
      String.fromEnvironment('FIREBASE_MEASUREMENT_ID');
  static const String _iosBundleId =
      String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');

  /// Optional test/diagnostics override for [defaultTargetPlatform].
  @visibleForTesting
  static TargetPlatform? debugTargetPlatformOverride;

  /// Optional test/diagnostics override for [kIsWeb].
  @visibleForTesting
  static bool? debugIsWebOverride;

  /// Clears test platform overrides.
  @visibleForTesting
  static void resetForTesting() {
    debugIsWebOverride = null;
    debugTargetPlatformOverride = null;
  }

  static bool get _isWeb => debugIsWebOverride ?? kIsWeb;

  static TargetPlatform get _platform =>
      debugTargetPlatformOverride ?? defaultTargetPlatform;

  /// Whether pinned Firebase plugins (`firebase_core`, `firebase_auth`,
  /// `cloud_firestore`, `firebase_storage`) support the current platform.
  ///
  /// Web, Android, iOS, and macOS are supported; native Windows and Linux
  /// desktop targets are not supported by these plugin versions.
  static bool get isSupportedPlatform {
    if (_isWeb) return true;
    return _platform == TargetPlatform.android ||
        _platform == TargetPlatform.iOS ||
        _platform == TargetPlatform.macOS;
  }

  /// Human-readable platform label for diagnostics and setup instructions.
  static String get platformLabel {
    if (_isWeb) return 'Web';
    return switch (_platform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.windows => 'Windows Desktop',
      TargetPlatform.linux => 'Linux Desktop',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }

  /// Returns `true` when minimum required Firebase options were provided via
  /// `--dart-define`.
  static bool get hasEnvironmentOptions =>
      _apiKey.isNotEmpty &&
      _appId.isNotEmpty &&
      _messagingSenderId.isNotEmpty &&
      _projectId.isNotEmpty;

  /// Builds [FirebaseOptions] from `--dart-define` values, or `null` if absent.
  static FirebaseOptions? fromEnvironment() {
    if (!hasEnvironmentOptions) return null;
    return FirebaseOptions(
      apiKey: _apiKey,
      appId: _appId,
      messagingSenderId: _messagingSenderId,
      projectId: _projectId,
      authDomain: _authDomain.isEmpty ? null : _authDomain,
      storageBucket: _storageBucket.isEmpty ? null : _storageBucket,
      measurementId: _measurementId.isEmpty ? null : _measurementId,
      iosBundleId: _iosBundleId.isEmpty ? null : _iosBundleId,
    );
  }

  /// Whether the current platform can attempt native default initialization
  /// using `google-services.json` (Android) or `GoogleService-Info.plist` (iOS/macOS).
  static bool get supportsNativeDefaultConfig {
    if (_isWeb) return false;
    return _platform == TargetPlatform.android ||
        _platform == TargetPlatform.iOS ||
        _platform == TargetPlatform.macOS;
  }

  /// Platform-specific setup guidance when Firebase configuration is missing or
  /// the platform is unsupported natively.
  static String get platformSetupInstructions {
    if (!isSupportedPlatform) {
      return '$platformLabel is not supported by the pinned Firebase desktop plugins '
          '(firebase_core 2.15.1 / firebase_auth 4.9.0 / cloud_firestore 4.9.1 / '
          'firebase_storage 11.2.6). Run Career Assistant on Web (Chrome), Android, '
          'iOS, or macOS.';
    }
    if (_isWeb) {
      return 'Run `flutterfire configure` (recommended) to generate '
          '`lib/firebase_options.dart`, or launch Web with `--dart-define` values '
          '(`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, '
          '`FIREBASE_PROJECT_ID`, `FIREBASE_AUTH_DOMAIN`, `FIREBASE_STORAGE_BUCKET`).';
    }
    if (_platform == TargetPlatform.android) {
      return 'Android Firebase configuration is missing. Run `flutterfire configure` '
          'to generate `lib/firebase_options.dart` and `android/app/google-services.json` '
          '(package `com.example.career_assistant`), and apply the '
          '`com.google.gms.google-services` Gradle plugin (see FIREBASE_SETUP.md).';
    }
    return '$platformLabel Firebase configuration is missing. Run `flutterfire configure` '
        'or add `GoogleService-Info.plist` for your Apple bundle ID (see FIREBASE_SETUP.md).';
  }
}
