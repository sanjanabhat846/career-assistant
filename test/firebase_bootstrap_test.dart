import 'package:career_assistant/config/firebase_config.dart';
import 'package:career_assistant/firebase_options.dart';
import 'package:career_assistant/main.dart';
import 'package:career_assistant/repositories/auth_repository.dart';
import 'package:career_assistant/screens/auth_gate.dart';
import 'package:career_assistant/services/auth_service.dart';
import 'package:career_assistant/services/cloud_history_firestore_service.dart';
import 'package:career_assistant/services/firebase_bootstrap.dart';
import 'package:career_assistant/services/firebase_storage_service.dart';
import 'package:career_assistant/services/firestore_profile_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    FirebaseBootstrap.resetForTesting();
    FirebaseConfig.resetForTesting();
  });

  tearDown(() {
    FirebaseBootstrap.resetForTesting();
    FirebaseConfig.resetForTesting();
  });

  group('FirebaseBootstrap & FirebaseConfig', () {
    test('returns ready immediately without calling initializeApp when already initialized',
        () async {
      FirebaseConfig.debugIsWebOverride = false;
      FirebaseConfig.debugTargetPlatformOverride = TargetPlatform.android;
      int initCallCount = 0;

      final state = await FirebaseBootstrap.initialize(
        hasAppsCheck: () => true,
        initializeCaller: ({FirebaseOptions? options}) async {
          initCallCount++;
          throw StateError('Should not be called when Firebase.apps is non-empty');
        },
      );

      expect(state.isConfigured, isTrue);
      expect(initCallCount, 0);
    });

    test('executes initializeCaller at most once across concurrent initialize() calls',
        () async {
      FirebaseConfig.debugIsWebOverride = true;
      int initCallCount = 0;

      const options = FirebaseOptions(
        apiKey: 'test-key',
        appId: '1:123:web:abc',
        messagingSenderId: '123',
        projectId: 'test-project',
      );

      final futures = await Future.wait([
        FirebaseBootstrap.initialize(
          options: options,
          hasAppsCheck: () => false,
          initializeCaller: ({FirebaseOptions? options}) async {
            initCallCount++;
            throw FirebaseException(
              plugin: 'core',
              code: 'not-initialized',
              message:
                  "Firebase has not been correctly initialized. Usually this means you've attempted to use a Firebase service before calling Firebase.initializeApp.",
            );
          },
        ),
        FirebaseBootstrap.initialize(
          options: options,
          hasAppsCheck: () => false,
        ),
      ]);

      expect(futures.length, 2);
      expect(initCallCount, 1);
      expect(futures[0].isConfigured, isFalse);
      expect(futures[1].isConfigured, isFalse);
    });

    test('converts core/not-initialized exception into actionable setup message on Android',
        () async {
      FirebaseConfig.debugIsWebOverride = false;
      FirebaseConfig.debugTargetPlatformOverride = TargetPlatform.android;

      final state = await FirebaseBootstrap.initialize(
        hasAppsCheck: () => false,
        initializeCaller: ({FirebaseOptions? options}) async {
          throw FirebaseException(
            plugin: 'core',
            code: 'not-initialized',
            message:
                "Firebase has not been correctly initialized. Usually this means you've attempted to use a Firebase service before calling Firebase.initializeApp.",
          );
        },
      );

      expect(state.isConfigured, isFalse);
      expect(state.isUnsupportedPlatform, isFalse);
      expect(state.errorMessage, contains('google-services.json'));
      expect(state.errorMessage, contains('flutterfire configure'));
      expect(
        state.errorMessage,
        isNot(contains('attempted to use a Firebase service')),
      );
    });

    test('returns unconfigured Web setup guidance without invoking initializeApp when options missing',
        () async {
      FirebaseConfig.debugIsWebOverride = true;
      int initCallCount = 0;

      final state = await FirebaseBootstrap.initialize(
        hasAppsCheck: () => false,
        initializeCaller: ({FirebaseOptions? options}) async {
          initCallCount++;
          throw StateError('Should not run on Web without options');
        },
      );

      expect(initCallCount, 0);
      expect(state.isConfigured, isFalse);
      expect(state.isUnsupportedPlatform, isFalse);
      expect(state.errorMessage, contains('flutterfire configure'));
      expect(state.errorMessage, contains('FIREBASE_API_KEY'));
    });

    test('reports explicit unsupported-platform state on Windows and Linux without calling initializeApp',
        () async {
      for (final desktop in [TargetPlatform.windows, TargetPlatform.linux]) {
        FirebaseBootstrap.resetForTesting();
        FirebaseConfig.resetForTesting();
        FirebaseConfig.debugIsWebOverride = false;
        FirebaseConfig.debugTargetPlatformOverride = desktop;
        bool called = false;

        final state = await FirebaseBootstrap.initialize(
          options: const FirebaseOptions(
            apiKey: 'k',
            appId: 'a',
            messagingSenderId: 'm',
            projectId: 'p',
          ),
          initializeCaller: ({FirebaseOptions? options}) async {
            called = true;
            throw UnimplementedError();
          },
        );

        expect(called, isFalse);
        expect(state.isConfigured, isFalse);
        expect(state.isUnsupportedPlatform, isTrue);
        expect(state.errorMessage, contains('not supported'));
      }
    });

    test('Firebase services throw clear domain exceptions instead of raw core/not-initialized when uninitialized',
        () async {
      final authService = FirebaseAuthService();
      await expectLater(
        authService.signInWithEmailAndPassword(
          email: 'a@b.com',
          password: 'password123',
        ),
        throwsA(isA<AuthException>().having(
          (e) => e.code,
          'code',
          'firebase-not-initialized',
        )),
      );

      final profileService = FirestoreProfileService();
      await expectLater(
        profileService.getProfile('uid_1'),
        throwsA(isA<ProfileServiceException>().having(
          (e) => e.code,
          'code',
          'firebase-not-initialized',
        )),
      );

      final historyService = FirestoreCloudHistoryDataSource();
      await expectLater(
        historyService.listResumes('uid_1'),
        throwsA(isA<CloudStorageException>().having(
          (e) => e.code,
          'code',
          'firebase-not-initialized',
        )),
      );

      final storageService = FirebaseResumeBlobStorage();
      await expectLater(
        storageService.uploadResumePdf(
          uid: 'uid_1',
          resumeId: 'res_1',
          fileName: 'cv.pdf',
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
        throwsA(isA<CloudStorageException>().having(
          (e) => e.code,
          'code',
          'firebase-not-initialized',
        )),
      );
    });
  });

  group('AuthGate & FirebaseSetupScreen', () {
    testWidgets(
        'never accesses FirebaseAuth when FirebaseInitState.ready is passed without initialized FirebaseApp',
        (tester) async {
      await tester.pumpWidget(
        const MyApp(
          firebaseState: FirebaseInitState.ready(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Firebase Configuration Required'), findsOneWidget);
      expect(find.text('Retry Firebase Initialization'), findsOneWidget);
      expect(find.byType(AuthGate), findsOneWidget);
    });

    testWidgets(
        'shows unsupported desktop platform card cleanly without repeated error banners',
        (tester) async {
      await tester.pumpWidget(
        const MyApp(
          firebaseState: FirebaseInitState.unsupportedPlatform(
            'Windows Desktop is not supported by the pinned Firebase desktop plugins.',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Unsupported Desktop Platform'), findsOneWidget);
      expect(
        find.textContaining('Windows Desktop is not supported'),
        findsOneWidget,
      );
      expect(find.text('Sign In to Career Assistant'), findsNothing);
    });

    testWidgets(
        'retry button in FirebaseSetupScreen triggers retryFirebaseInitialization',
        (tester) async {
      int retryCalls = 0;
      final provider = AuthProvider(
        firebaseState: const FirebaseInitState.unconfigured(
          'Missing config for test.',
        ),
        retryInit: () async {
          retryCalls++;
          return const FirebaseInitState.unconfigured(
            'Still unconfigured after retry.',
          );
        },
      );

      final ok = await provider.retryFirebaseInitialization();
      expect(ok, isFalse);
      expect(retryCalls, 1);
      expect(provider.status, AuthStatus.unconfigured);
      expect(provider.firebaseConfigError, 'Still unconfigured after retry.');
      provider.dispose();
    });
  });

  group('DefaultFirebaseOptions integration', () {
    test(
        'initializes Android (via currentPlatform) and Web using career-assistant-3f127 options',
        () async {
      FirebaseBootstrap.resetForTesting();
      FirebaseConfig.resetForTesting();
      FirebaseConfig.debugIsWebOverride = false;
      FirebaseConfig.debugTargetPlatformOverride = TargetPlatform.android;
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);

      FirebaseOptions? androidReceived;
      final androidState = await FirebaseBootstrap.initialize(
        hasAppsCheck: () => false,
        currentPlatformOptions: () => DefaultFirebaseOptions.currentPlatform,
        initializeCaller: ({FirebaseOptions? options}) async {
          androidReceived = options;
          throw FirebaseException(plugin: 'core', code: 'duplicate-app');
        },
      );

      expect(androidState.isConfigured, isTrue);
      expect(androidReceived, isNotNull);
      expect(androidReceived!.projectId, 'career-assistant-3f127');
      expect(androidReceived!.appId, DefaultFirebaseOptions.android.appId);

      // Verify Web configuration options pass cleanly into FirebaseBootstrap
      FirebaseBootstrap.resetForTesting();
      FirebaseConfig.resetForTesting();
      FirebaseConfig.debugIsWebOverride = true;

      FirebaseOptions? webReceived;
      final webState = await FirebaseBootstrap.initialize(
        hasAppsCheck: () => false,
        currentPlatformOptions: () => DefaultFirebaseOptions.web,
        initializeCaller: ({FirebaseOptions? options}) async {
          webReceived = options;
          throw FirebaseException(plugin: 'core', code: 'duplicate-app');
        },
      );

      expect(webState.isConfigured, isTrue);
      expect(webReceived, isNotNull);
      expect(webReceived!.projectId, 'career-assistant-3f127');
      expect(webReceived!.appId, DefaultFirebaseOptions.web.appId);
    });

    test(
        'proceeds with initializeApp on Web even when Firebase.apps probe throws not-initialized before JS SDK injection',
        () async {
      FirebaseBootstrap.resetForTesting();
      FirebaseConfig.resetForTesting();
      FirebaseConfig.debugIsWebOverride = true;

      int initCallCount = 0;
      final state = await FirebaseBootstrap.initialize(
        hasAppsCheck: () {
          throw FirebaseException(
            plugin: 'core',
            code: 'not-initialized',
            message: 'Firebase has not been correctly initialized.',
          );
        },
        currentPlatformOptions: () => DefaultFirebaseOptions.web,
        initializeCaller: ({FirebaseOptions? options}) async {
          initCallCount++;
          throw FirebaseException(plugin: 'core', code: 'duplicate-app');
        },
      );

      expect(initCallCount, 1);
      expect(state.isConfigured, isTrue);
    });
  });
}
