import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../config/firebase_config.dart';

/// Represents whether Firebase was successfully initialized for this build.
class FirebaseInitState {
  final bool isConfigured;
  final bool isUnsupportedPlatform;
  final String? errorMessage;

  const FirebaseInitState({
    required this.isConfigured,
    this.isUnsupportedPlatform = false,
    this.errorMessage,
  });

  const FirebaseInitState.ready()
      : isConfigured = true,
        isUnsupportedPlatform = false,
        errorMessage = null;

  const FirebaseInitState.unconfigured(String message)
      : isConfigured = false,
        isUnsupportedPlatform = false,
        errorMessage = message;

  const FirebaseInitState.unsupportedPlatform(String message)
      : isConfigured = false,
        isUnsupportedPlatform = true,
        errorMessage = message;
}

/// Callback signature for initializing Firebase (overridable in unit tests).
typedef FirebaseInitCaller = Future<FirebaseApp> Function({
  FirebaseOptions? options,
});

/// Initializes Firebase at most once without hardcoded credentials and reports
/// actionable setup or platform status.
class FirebaseBootstrap {
  FirebaseBootstrap._();

  static const String setupHelpMessage =
      'Firebase is not configured for this build. Run `flutterfire configure` '
      'or follow FIREBASE_SETUP.md to add your Firebase config '
      '(google-services.json, GoogleService-Info.plist, or --dart-define values).';

  static Future<FirebaseInitState>? _inFlightOrCompleted;

  @visibleForTesting
  static void resetForTesting() {
    _inFlightOrCompleted = null;
  }

  /// Safely initializes Firebase exactly once for the process.
  ///
  /// Supply [currentPlatformOptions] (typically
  /// `() => DefaultFirebaseOptions.currentPlatform`) or explicit [options].
  /// Evaluates [currentPlatformOptions] lazily inside platform and duplicate
  /// guards so unsupported targets (e.g. Linux/Windows) never crash before
  /// [AuthGate] can display a helpful message.
  static Future<FirebaseInitState> initialize({
    FirebaseOptions? options,
    FirebaseOptions Function()? currentPlatformOptions,
    bool forceRetry = false,
    @visibleForTesting FirebaseInitCaller? initializeCaller,
    @visibleForTesting bool Function()? hasAppsCheck,
  }) {
    if (forceRetry) {
      _inFlightOrCompleted = null;
    }
    return _inFlightOrCompleted ??= _performInitialize(
      options: options,
      currentPlatformOptions: currentPlatformOptions,
      initializeCaller: initializeCaller ??
          ({FirebaseOptions? options}) => Firebase.initializeApp(options: options),
      hasAppsCheck: hasAppsCheck ?? () => Firebase.apps.isNotEmpty,
    );
  }

  static Future<FirebaseInitState> _performInitialize({
    required FirebaseOptions? options,
    required FirebaseOptions Function()? currentPlatformOptions,
    required FirebaseInitCaller initializeCaller,
    required bool Function() hasAppsCheck,
  }) async {
    if (!FirebaseConfig.isSupportedPlatform) {
      return FirebaseInitState.unsupportedPlatform(
        FirebaseConfig.platformSetupInstructions,
      );
    }

    FirebaseOptions? effectiveOptions;
    try {
      bool alreadyInitialized = false;
      try {
        alreadyInitialized = hasAppsCheck();
      } catch (_) {
        // On firebase_core_web 2.8.0, reading Firebase.apps before the first
        // initializeApp() throws [core/not-initialized] until JS SDK scripts load.
      }
      if (alreadyInitialized) {
        return const FirebaseInitState.ready();
      }

      effectiveOptions = options ??
          (currentPlatformOptions != null ? currentPlatformOptions() : null) ??
          FirebaseConfig.fromEnvironment();
      if (effectiveOptions != null) {
        await initializeCaller(options: effectiveOptions);
        return const FirebaseInitState.ready();
      }

      if (FirebaseConfig.supportsNativeDefaultConfig) {
        await initializeCaller();
        return const FirebaseInitState.ready();
      }

      return FirebaseInitState.unconfigured(
        FirebaseConfig.platformSetupInstructions,
      );
    } on UnsupportedError {
      return FirebaseInitState.unsupportedPlatform(
        FirebaseConfig.platformSetupInstructions,
      );
    } on FirebaseException catch (e) {
      if (e.code.toLowerCase() == 'duplicate-app') {
        return const FirebaseInitState.ready();
      }
      if (effectiveOptions == null && _isMissingConfigException(e)) {
        return FirebaseInitState.unconfigured(
          FirebaseConfig.platformSetupInstructions,
        );
      }
      final detail = e.message?.trim();
      return FirebaseInitState.unconfigured(
        detail != null && detail.isNotEmpty
            ? 'Firebase initialization failed (${e.code}): $detail'
            : 'Firebase initialization failed (${e.code}).',
      );
    } on MissingPluginException {
      return FirebaseInitState.unsupportedPlatform(
        FirebaseConfig.platformSetupInstructions,
      );
    } on PlatformException catch (e) {
      final msg = e.message?.trim();
      if (effectiveOptions == null &&
          msg != null &&
          (msg.toLowerCase().contains('not been correctly initialized') ||
              msg.toLowerCase().contains('default firebaseapp') ||
              msg.toLowerCase().contains('google-services') ||
              msg.toLowerCase().contains('api key'))) {
        return FirebaseInitState.unconfigured(
          FirebaseConfig.platformSetupInstructions,
        );
      }
      return FirebaseInitState.unconfigured(
        msg != null && msg.isNotEmpty
            ? 'Firebase initialization failed: $msg'
            : FirebaseConfig.platformSetupInstructions,
      );
    } catch (e) {
      if (effectiveOptions != null) {
        return FirebaseInitState.unconfigured(
          'Firebase initialization failed: $e',
        );
      }
      return FirebaseInitState.unconfigured(
        FirebaseConfig.platformSetupInstructions,
      );
    }
  }

  static bool _isMissingConfigException(FirebaseException e) {
    final code = e.code.toLowerCase();
    final msg = (e.message ?? '').toLowerCase();
    return code == 'not-initialized' ||
        code == 'no-app' ||
        msg.contains('not been correctly initialized') ||
        msg.contains('has not been initialized') ||
        msg.contains('default firebaseapp') ||
        msg.contains('no firebase app');
  }
}
