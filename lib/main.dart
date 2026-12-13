import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'repositories/auth_repository.dart';
import 'repositories/cloud_resume_repository.dart';
import 'screens/auth_gate.dart';
import 'services/backend_analyzer_service.dart';
import 'services/firebase_bootstrap.dart';
import 'services/locale_provider.dart';
import 'services/storage_service.dart';
import 'services/theme_provider.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final firebaseState = await FirebaseBootstrap.initialize(
    currentPlatformOptions: () => DefaultFirebaseOptions.currentPlatform,
  );
  runApp(MyApp(firebaseState: firebaseState));
}

/// Root Career Assistant application widget.
class MyApp extends StatelessWidget {
  final FirebaseInitState firebaseState;
  final AuthRepository? authRepository;
  final CloudResumeRepository? cloudRepository;

  const MyApp({
    super.key,
    this.firebaseState = const FirebaseInitState.unconfigured(
      FirebaseBootstrap.setupHelpMessage,
    ),
    this.authRepository,
    this.cloudRepository,
  });

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => StorageService()),
        ChangeNotifierProvider(
          create: (_) => AuthProvider(
            firebaseState: firebaseState,
            repository: authRepository,
          ),
        ),
        ChangeNotifierProxyProvider<AuthProvider, CloudResumeRepository>(
          create: (_) =>
              cloudRepository ??
              CloudResumeRepository(
                firebaseConfigured: firebaseState.isConfigured,
              ),
          update: (_, auth, repo) {
            final activeRepo = repo ??
                CloudResumeRepository(
                  firebaseConfigured: auth.isFirebaseConfigured,
                );
            activeRepo.syncForUser(
              auth.isFirebaseConfigured ? auth.authUser?.uid : null,
            );
            return activeRepo;
          },
        ),
        ProxyProvider<AuthProvider, BackendAnalyzerService>(
          update: (_, auth, previous) =>
              previous ??
              BackendAnalyzerService(
                idTokenProvider: auth.getIdToken,
                userIdProvider: () => auth.authUser?.uid,
              ),
        ),
      ],
      child: Consumer2<ThemeProvider, LocaleProvider>(
        builder: (context, themeProvider, localeProvider, _) {
          return MaterialApp(
            onGenerateTitle: (ctx) => AppLocalizations.of(ctx).appTitle,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            locale: localeProvider.locale,
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              AppLocalizations.fallbackMaterialDelegate,
              AppLocalizations.fallbackWidgetsDelegate,
              AppLocalizations.fallbackCupertinoDelegate,
            ],
            builder: (context, child) {
              final media = MediaQuery.of(context);
              final systemScale = media.textScaler.scale(1.0);
              final effectiveScale =
                  (systemScale * themeProvider.textScaleFactor)
                      .clamp(0.85, 2.0);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(effectiveScale),
                  disableAnimations:
                      media.disableAnimations || themeProvider.reduceMotion,
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: const AuthGate(),
          );
        },
      ),
    );
  }
}
