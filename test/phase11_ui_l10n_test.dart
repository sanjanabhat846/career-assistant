import 'package:career_assistant/main.dart';
import 'package:career_assistant/models/user_profile.dart';
import 'package:career_assistant/repositories/cloud_resume_repository.dart';
import 'package:career_assistant/services/auth_service.dart';
import 'package:career_assistant/services/firebase_bootstrap.dart';
import 'package:career_assistant/widgets/app_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_test.dart';

void main() {
  testWidgets(
      'Supports localization switching (en/hi/es), text scaling, reduce motion, and back navigation',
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
    final cloudRepo = CloudResumeRepository(firebaseConfigured: false);
    addTearDown(repo.dispose);

    await tester.pumpWidget(
      MyApp(
        firebaseState: const FirebaseInitState.ready(),
        authRepository: repo,
        cloudRepository: cloudRepo,
      ),
    );
    await tester.pumpAndSettle();

    // Navigate to Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();

    // Verify Text Size scaling & Reduce Motion accessibility controls
    await tester.ensureVisible(find.text('Large'));
    await tester.tap(find.text('Large'));
    await tester.pumpAndSettle();

    final reduceMotionTile =
        find.widgetWithText(SwitchListTile, 'Reduce Motion');
    await tester.ensureVisible(reduceMotionTile);
    await tester.tap(reduceMotionTile);
    await tester.pumpAndSettle();

    // Switch Language to Hindi ('hi')
    await tester.ensureVisible(find.text('English (English)'));
    await tester.tap(find.text('English (English)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('हिन्दी (Hindi)').last);
    await tester.pumpAndSettle();

    expect(find.text('सेटिंग्स'), findsWidgets);
    expect(find.text('होम'), findsOneWidget);

    // Switch Language to Spanish ('es')
    await tester.ensureVisible(find.text('हिन्दी (Hindi)'));
    await tester.tap(find.text('हिन्दी (Hindi)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Español (Spanish)').last);
    await tester.pumpAndSettle();

    expect(find.text('Ajustes'), findsWidgets);
    expect(find.text('Inicio'), findsOneWidget);

    // System Back from non-Home tab returns to Home tab ('Inicio')
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('Bienvenido de nuevo, Alex'), findsOneWidget);
  });

  testWidgets('Renders responsive desktop NavigationRail and narrow mobile without overflow',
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
    final cloudRepo = CloudResumeRepository(firebaseConfigured: false);
    addTearDown(repo.dispose);

    // Wide Desktop viewport -> NavigationRail
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MyApp(
        firebaseState: const FirebaseInitState.ready(),
        authRepository: repo,
        cloudRepository: cloudRepo,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    // Narrow mobile viewport (320x640) -> NavigationBar without overflow
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('AppSuccessBanner renders accessible live success message',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppSuccessBanner(message: 'Saved cleanly'),
        ),
      ),
    );
    expect(find.text('Saved cleanly'), findsOneWidget);
  });
}
