import 'dart:async';

import 'package:career_assistant/main.dart';
import 'package:career_assistant/models/resume_analysis.dart';
import 'package:career_assistant/models/user_profile.dart';
import 'package:career_assistant/repositories/auth_repository.dart';
import 'package:career_assistant/screens/result_screen.dart';
import 'package:career_assistant/services/ai_service.dart';
import 'package:career_assistant/services/auth_service.dart';
import 'package:career_assistant/services/firebase_bootstrap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthRepository implements AuthRepository {
  late final StreamController<AuthUserSnapshot?> _controller =
      StreamController<AuthUserSnapshot?>.broadcast(
    onListen: () => _controller.add(_currentUser),
  );
  AuthUserSnapshot? _currentUser;
  UserProfile? storedProfile;
  bool verifyOnReload = false;
  bool shouldFailLogin = false;
  bool shouldRateLimitResend = false;
  String? lastPasswordResetEmail;

  FakeAuthRepository({
    AuthUserSnapshot? initialUser,
    this.storedProfile,
  }) : _currentUser = initialUser;

  @override
  Stream<AuthUserSnapshot?> authStateChanges() => _controller.stream;

  @override
  AuthUserSnapshot? get currentUser => _currentUser;

  @override
  Future<UserProfile> signUp({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String country,
    required String degree,
  }) async {
    _currentUser = AuthUserSnapshot(
      uid: 'uid-1',
      email: email.trim(),
      displayName: name.trim(),
      emailVerified: false,
    );
    storedProfile = UserProfile(
      uid: 'uid-1',
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim(),
      country: country,
      degree: degree,
      emailVerified: false,
    );
    _controller.add(_currentUser);
    return storedProfile!;
  }

  @override
  Future<UserProfile?> signIn({
    required String email,
    required String password,
  }) async {
    if (shouldFailLogin) {
      throw const AuthException(
        'invalid-credential',
        'Invalid email or password. Please check your credentials.',
      );
    }
    _currentUser = AuthUserSnapshot(
      uid: 'uid-1',
      email: email.trim(),
      displayName: storedProfile?.name ?? 'Alex',
      emailVerified: true,
    );
    storedProfile ??= UserProfile(
      uid: 'uid-1',
      name: 'Alex',
      email: email.trim(),
      phone: '9999999999',
      country: 'India',
      degree: 'B.Tech',
      emailVerified: true,
    );
    _controller.add(_currentUser);
    return storedProfile;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    lastPasswordResetEmail = email.trim();
  }

  @override
  Future<void> sendEmailVerification() async {
    if (shouldRateLimitResend) {
      throw const AuthException(
        'too-many-requests',
        'Too many verification or sign-in requests from this device right now.',
      );
    }
  }

  @override
  Future<AuthUserSnapshot?> reloadCurrentUser() async {
    if (_currentUser != null && verifyOnReload) {
      _currentUser = AuthUserSnapshot(
        uid: _currentUser!.uid,
        email: _currentUser!.email,
        displayName: _currentUser!.displayName,
        emailVerified: true,
      );
      _controller.add(_currentUser);
    }
    return _currentUser;
  }

  @override
  Future<String?> getIdToken() async =>
      _currentUser == null ? null : 'fake-token-${_currentUser!.uid}';

  @override
  Future<UserProfile?> loadUserProfile(AuthUserSnapshot user) async {
    return storedProfile;
  }

  @override
  Future<UserProfile> saveUserProfile(UserProfile profile) async {
    storedProfile = profile;
    return profile;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  testWidgets('Shows unconfigured Firebase setup screen when Firebase is absent',
      (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    expect(find.text('Firebase Configuration Required'), findsOneWidget);
    expect(find.textContaining('flutterfire configure'), findsWidgets);
    expect(find.text('Sign In to Career Assistant'), findsNothing);
  });

  testWidgets('Validates login form and displays auth error banner',
      (tester) async {
    final repo = FakeAuthRepository()..shouldFailLogin = true;
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MyApp(
        firebaseState: const FirebaseInitState.ready(),
        authRepository: repo,
      ),
    );
    await tester.pumpAndSettle();

    // Empty submit triggers validation errors
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pump();
    expect(find.text('Email is required'), findsOneWidget);
    expect(find.text('Password is required'), findsOneWidget);

    // Invalid credentials show mapped error message
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'alex@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'wrongpass',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await tester.pumpAndSettle();

    expect(
      find.text('Invalid email or password. Please check your credentials.'),
      findsOneWidget,
    );

    // Forgot password flow sends reset email
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Send Reset Link'));
    await tester.pumpAndSettle();
    expect(repo.lastPasswordResetEmail, 'alex@example.com');
  });

  testWidgets('Sign up preserves profile fields and routes to email verification',
      (tester) async {
    final repo = FakeAuthRepository();
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MyApp(
        firebaseState: const FirebaseInitState.ready(),
        authRepository: repo,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Name'),
      'Sanjana Bhat',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'sanjana@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone'),
      '9876543210',
    );

    await tester.tap(find.text('Select Country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('India').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Select Degree'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('B.Tech').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret123',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm Password'),
      'secret123',
    );

    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Create Account'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm Your Email Address'), findsOneWidget);
    expect(repo.storedProfile?.country, 'India');
    expect(repo.storedProfile?.degree, 'B.Tech');
  });

  testWidgets('Authenticated session renders 5 tabs, profile save, and theme toggle',
      (tester) async {
    const user = AuthUserSnapshot(
      uid: 'uid-1',
      email: 'alex@example.com',
      displayName: 'Alex',
      emailVerified: true,
    );
    const profile = UserProfile(
      uid: 'uid-1',
      name: 'Alex',
      email: 'alex@example.com',
      phone: '9876543210',
      country: 'India',
      degree: 'B.Tech',
      emailVerified: true,
    );
    final repo = FakeAuthRepository(initialUser: user, storedProfile: profile);
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MyApp(
        firebaseState: const FirebaseInitState.ready(),
        authRepository: repo,
      ),
    );
    await tester.pumpAndSettle();

    // Home dashboard & 5 navigation destinations
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Resume Analysis'), findsOneWidget);
    expect(find.text('Career'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Navigate to Profile & update target role
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Personal & Academic Details'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Target Role (Optional)'),
      'Flutter Developer',
    );
    await tester.ensureVisible(
      find.widgetWithText(ElevatedButton, 'Save Profile'),
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Save Profile'));
    await tester.pumpAndSettle();
    expect(repo.storedProfile?.targetRole, 'Flutter Developer');

    // Navigate to Settings & toggle Dark Mode
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(SwitchListTile, 'Dark Mode'));
    await tester.pumpAndSettle();

    final materialApp = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(materialApp.themeMode, ThemeMode.dark);
  });

  testWidgets('ResultScreen renders detected skills and company compatibility',
      (tester) async {
    final analysis = ResumeAnalysisResult(
      fileName: 'alex_resume.pdf',
      extractedText: 'Python API SQL Flutter',
      matchedSkills: const ['python', 'api', 'sql', 'flutter'],
      missingSkills: const ['java', 'node'],
      companyMatches: const [
        CompanyMatch(
          companyName: 'Google',
          requiredSkills: ['python', 'api', 'sql'],
          matchedSkills: ['python', 'api', 'sql'],
          missingSkills: [],
          matchPercentage: 100,
        ),
      ],
      analyzedAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(home: ResultScreen(result: analysis)),
    );

    expect(find.text('Analysis Results'), findsOneWidget);
    expect(find.text('100%'), findsWidgets);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('PYTHON'), findsOneWidget);
  });

  test('AIService extracts skills and computes company match summary', () async {
    final summary = await AIService.analyzeWithCompanies(
      'Experienced with Python, SQL, and REST API development.',
    );

    expect(summary, contains('python'));
    expect(summary, contains('sql'));
    expect(summary, contains('api'));
    expect(summary, contains('Google → 100%'));
  });

  testWidgets(
      'EmailVerificationScreen activates cooldown and surfaces friendly notice on too-many-requests',
      (tester) async {
    const user = AuthUserSnapshot(
      uid: 'uid-2',
      email: 'verify@example.com',
      displayName: 'Test User',
      emailVerified: false,
    );
    final repo = FakeAuthRepository(initialUser: user)
      ..shouldRateLimitResend = true;
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MyApp(
        firebaseState: const FirebaseInitState.ready(),
        authRepository: repo,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Confirm Your Email Address'), findsOneWidget);
    await tester.tap(find.text('Resend Verification Email'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Too many verification or sign-in requests'),
      findsOneWidget,
    );
    expect(
      find.text('Resend Cooldown Active — Wait a Moment'),
      findsOneWidget,
    );
  });
}
