import 'dart:async';

import 'package:campus_navigator/core/config.dart';
import 'package:campus_navigator/data/fake_seed.dart';
import 'package:campus_navigator/state/controllers.dart';
import 'package:campus_navigator/ui/app_root.dart';
import 'package:campus_navigator/ui/auth/auth_flow_screen.dart';
import 'package:campus_navigator/ui/auth/register_university_screen.dart';
import 'package:campus_navigator/ui/theme/campus_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _configureTestView(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  double textScale = 1.0,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);

  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

Widget _wrapWithProviders({
  required AuthController auth,
  Widget? child,
  bool skipIntro = true,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthController>.value(value: auth),
      ChangeNotifierProvider<SectionsController>(
        create: (_) => SectionsController(),
      ),
      ChangeNotifierProvider<LocationsController>(
        create: (_) => LocationsController(),
      ),
      ChangeNotifierProvider<RoutesController>(
        create: (_) => RoutesController(),
      ),
      ChangeNotifierProvider<NavigationController>(
        create: (ctx) => NavigationController(ctx.read<RoutesController>()),
      ),
      ChangeNotifierProvider<SupportController>(
        create: (_) => SupportController(auth),
      ),
      ChangeNotifierProvider<NavigatorChatController>(
        create: (ctx) =>
            NavigatorChatController(auth, ctx.read<SupportController>()),
      ),
      ChangeNotifierProvider<LocationCaptureController>(
        create: (ctx) => LocationCaptureController(
          locationsController: ctx.read<LocationsController>(),
          authController: auth,
        ),
      ),
      ChangeNotifierProvider<UiPreferencesController>(
        create: (_) => UiPreferencesController(),
      ),
    ],
    child: child ?? AppRoot(skipIntro: skipIntro),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Auth Entry Flow & Secure Admin Provisioning Tests', () {
    testWidgets(
      '1. Welcome shows Sign in, Create account, and Register your university card; tapping opens RegisterUniversityScreen with 19 requirements & support email',
      (tester) async {
        _configureTestView(tester);
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        await tester.pumpWidget(_wrapWithProviders(auth: auth));
        await tester.pumpAndSettle();

        expect(find.text('Sign in'), findsOneWidget);
        expect(find.text('Create account'), findsOneWidget);
        expect(
          find.byKey(const Key('welcome_register_university_card')),
          findsOneWidget,
        );
        expect(find.text('Want to register your university?'), findsOneWidget);
        expect(find.text('Contact our support team'), findsOneWidget);

        await tester.ensureVisible(
          find.byKey(const Key('welcome_register_university_card')),
        );
        await tester.tap(
          find.byKey(const Key('welcome_register_university_card')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Register your university'), findsOneWidget);
        expect(find.text(kSupportEmail), findsWidgets);
        expect(
          find.byKey(const Key('university_requirements_section')),
          findsOneWidget,
        );
        expect(kUniversityRegistrationRequirements.length, equals(19));
      },
    );

    testWidgets(
      '2. Sign-in: switching to Admin hides Google button & Create account link, shows admin info banner; switching back restores them; choice persists',
      (tester) async {
        _configureTestView(tester);
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        await tester.pumpWidget(_wrapWithProviders(auth: auth));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('welcome_login_btn')));
        await tester.pumpAndSettle();

        // Default is User mode
        expect(find.byKey(const Key('login_google_button')), findsOneWidget);
        expect(
          find.byKey(const Key('login_create_account_link')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('admin_provisioned_info_banner')),
          findsNothing,
        );

        // Switch to Admin tab
        await tester.tap(find.byKey(const Key('role_tab_admin')));
        await tester.pumpAndSettle();

        expect(find.text('Official email'), findsOneWidget);
        expect(find.text('Sign in as Admin'), findsOneWidget);
        expect(find.byKey(const Key('login_google_button')), findsNothing);
        expect(
          find.byKey(const Key('login_create_account_link')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('admin_provisioned_info_banner')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Admin accounts are issued by our support team after verification.',
          ),
          findsOneWidget,
        );

        // Verify persistence in SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getBool('auth_last_signin_admin'), isTrue);

        // Switch back to User tab
        await tester.tap(find.byKey(const Key('role_tab_user')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('login_google_button')), findsOneWidget);
        expect(
          find.byKey(const Key('login_create_account_link')),
          findsOneWidget,
        );
        expect(prefs.getBool('auth_last_signin_admin'), isFalse);
      },
    );

    testWidgets(
      '3. Sign-up screen contains NO role selector or admin option and shows Account type: User chip',
      (tester) async {
        _configureTestView(tester);
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        await tester.pumpWidget(_wrapWithProviders(auth: auth));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('welcome_create_account_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('signup_account_type_chip')),
          findsOneWidget,
        );
        expect(find.text('Account type: User'), findsOneWidget);

        // Verify NO role selector exists anywhere on Sign-Up screen
        expect(find.byKey(const Key('role_tab_admin')), findsNothing);
        expect(find.byKey(const Key('role_tab_user')), findsNothing);
        expect(find.text('Sign in as Admin'), findsNothing);
        expect(
          find.text('University admin? Register your university'),
          findsOneWidget,
        );
      },
    );

    test(
      '4. signUp payload contains ONLY full_name in metadata (no role or authorization field) and creates role = user',
      () async {
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        final err = await auth.signUp(
          'Zainab Tariq',
          'zainab.tariq@nu.edu.pk',
          'StrongPass123!',
        );

        expect(err, isNull);
        expect(auth.lastSignUpPayload, isNotNull);
        final data =
            auth.lastSignUpPayload!['data'] as Map<String, dynamic>;
        expect(data.keys.toList(), equals(<String>['full_name']));
        expect(data['full_name'], equals('Zainab Tariq'));
        expect(data.containsKey('role'), isFalse);
        expect(data.containsKey('app_metadata'), isFalse);
        expect(auth.user?.role, equals(UserRole.user));
        expect(auth.isAdmin, isFalse);
      },
    );

    test(
      '5. Wrong-tab logins & Google-on-admin: user on Admin tab -> signed out; admin on User tab -> signed out; admin via Google -> signed out',
      () async {
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        // (a) Normal user on Admin tab -> signed out + generic denial
        final errUserOnAdmin = await auth.signIn(
          'student@campus.edu',
          'student123',
          adminPortal: true,
        );
        expect(
          errUserOnAdmin,
          equals(
            "These credentials don't have admin access. Use the User tab or contact support.",
          ),
        );
        expect(auth.status, equals(AuthStatus.signedOut));
        expect(auth.user, isNull);
        expect(auth.isAdmin, isFalse);

        // (b) Admin account on User tab -> signed out + "use the Admin tab"
        final errAdminOnUser = await auth.signIn(
          'active.admin@campus.edu',
          'StrongAdminPassword#2026',
          adminPortal: false,
        );
        expect(
          errAdminOnUser,
          equals(
            'This is an admin account. Please sign in using the Admin tab.',
          ),
        );
        expect(auth.status, equals(AuthStatus.signedOut));
        expect(auth.user, isNull);

        // (c) Admin account via Google provider -> signed out + email/password required
        final errGoogleAdmin = await auth.simulateGoogleSessionForTest(
          const AppUser(
            id: 'usr-admin-google',
            email: 'active.admin@campus.edu',
            fullName: 'Dr. Tariq Mahmood',
            role: UserRole.admin,
          ),
        );
        expect(
          errGoogleAdmin,
          equals('Admins must sign in with email and password.'),
        );
        expect(auth.status, equals(AuthStatus.signedOut));
        expect(auth.user, isNull);
      },
    );

    testWidgets(
      '6. Register University: all contact tiles render, empty config hides tiles, failed launch shows SnackBar + Copy fallback, mailto/WhatsApp URLs encoded',
      (tester) async {
        _configureTestView(tester);
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        // Verify URI encoding
        final mailto = RegisterUniversityScreen.buildSupportMailtoUri(
          'raastasupport2026@gmail.com',
        );
        expect(mailto.scheme, equals('mailto'));
        expect(mailto.path, equals('raastasupport2026@gmail.com'));
        expect(
          mailto.query,
          contains('University%20registration%20request%20-%20Campus%20Navigator'),
        );

        final wa = RegisterUniversityScreen.buildSupportWhatsAppUri(
          '923001234567',
        );
        expect(wa.scheme, equals('https'));
        expect(wa.host, equals('wa.me'));
        expect(wa.path, equals('/923001234567'));

        // Render with all 3 constants and a failing launcher to test SnackBar + Copy fallback
        Uri? attemptedUri;
        await tester.pumpWidget(
          _wrapWithProviders(
            auth: auth,
            child: MaterialApp(
              home: RegisterUniversityScreen(
                onBackToWelcome: () {},
                onSignInAsAdmin: () {},
                supportEmail: 'raastasupport2026@gmail.com',
                supportWhatsApp: '923001234567',
                supportPhone: '+923001234567',
                urlLauncherOverride: (uri) async {
                  attemptedUri = uri;
                  return false; // simulate missing mail app
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('support_tile_email')), findsOneWidget);
        expect(find.byKey(const Key('support_tile_whatsapp')), findsOneWidget);
        expect(find.byKey(const Key('support_tile_call')), findsOneWidget);

        await tester.ensureVisible(find.byKey(const Key('support_tile_email')));
        await tester.tap(find.byKey(const Key('support_tile_email')));
        await tester.pumpAndSettle();

        expect(attemptedUri?.scheme, equals('mailto'));
        expect(find.textContaining('Could not open Email'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);

        // Now render with empty WhatsApp & Phone config -> tiles hidden
        await tester.pumpWidget(
          _wrapWithProviders(
            auth: auth,
            child: MaterialApp(
              home: RegisterUniversityScreen(
                onBackToWelcome: () {},
                onSignInAsAdmin: () {},
                supportEmail: 'raastasupport2026@gmail.com',
                supportWhatsApp: '',
                supportPhone: '',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('support_tile_email')), findsOneWidget);
        expect(find.byKey(const Key('support_tile_whatsapp')), findsNothing);
        expect(find.byKey(const Key('support_tile_call')), findsNothing);
      },
    );

    testWidgets(
      '7. Request Access Form: field validation, honeypot trap, double-tap prevention, error preserves data, and success card',
      (tester) async {
        _configureTestView(tester, size: const Size(412, 915));
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        // Unit-level honeypot check: filled honeypot silently succeeds without storing payload
        final honeypotErr = await auth.submitAdminAccessRequest(
          university: 'FAST-NUCES Islamabad',
          name: 'Bot User',
          designation: 'Registrar',
          email: 'registrar@nu.edu.pk',
          phone: '+923001234567',
          honeypot: 'https://spam.example.com',
        );
        expect(honeypotErr, isNull);
        expect(auth.lastAccessRequestPayload, isNull);

        int handlerCalls = 0;
        bool shouldFail = true;
        final completer = Completer<String?>();

        auth.testAccessRequestHandler = (payload) async {
          handlerCalls++;
          if (shouldFail) {
            return 'Could not submit your request right now. Please try again later.';
          }
          return completer.future;
        };

        await tester.pumpWidget(
          _wrapWithProviders(
            auth: auth,
            child: MaterialApp(
              home: RegisterUniversityScreen(
                onBackToWelcome: () {},
                onSignInAsAdmin: () {},
                initialShowForm: true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Empty submit triggers validation error
        await tester.ensureVisible(find.byKey(const Key('req_submit_btn')));
        await tester.tap(find.byKey(const Key('req_submit_btn')));
        await tester.pumpAndSettle();
        expect(
          find.text('University name must be between 2 and 120 characters.'),
          findsOneWidget,
        );

        // Fill valid data
        await tester.enterText(
          find.byKey(const Key('req_university_field')),
          'FAST-NUCES Islamabad Campus',
        );
        await tester.enterText(
          find.byKey(const Key('req_name_field')),
          'Dr. Kamran Siddiqui',
        );
        await tester.enterText(
          find.byKey(const Key('req_designation_field')),
          'Registrar Office',
        );
        await tester.enterText(
          find.byKey(const Key('req_email_field')),
          'kamran.siddiqui@nu.edu.pk',
        );
        await tester.enterText(
          find.byKey(const Key('req_phone_field')),
          '+923001234567',
        );
        await tester.enterText(
          find.byKey(const Key('req_message_field')),
          'HEC recognized public charter university.',
        );

        // First submit fails -> error banner shown & entered data preserved
        await tester.ensureVisible(find.byKey(const Key('req_submit_btn')));
        await tester.tap(find.byKey(const Key('req_submit_btn')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('request_access_error_banner')),
          findsOneWidget,
        );
        expect(
          find.text('FAST-NUCES Islamabad Campus'),
          findsOneWidget,
        );
        expect(handlerCalls, equals(1));

        // Now allow success and test double-tap prevention while in flight
        shouldFail = false;
        await tester.ensureVisible(find.byKey(const Key('req_submit_btn')));
        await tester.tap(find.byKey(const Key('req_submit_btn')));
        await tester.pump();
        // Second tap while submitting is ignored
        await tester.tap(find.byKey(const Key('req_submit_btn')), warnIfMissed: false);
        expect(handlerCalls, equals(2));

        completer.complete(null);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('request_access_success_card')),
          findsOneWidget,
        );
        expect(
          find.text(
            'Request received. Our support team will contact you using the details you provided.',
          ),
          findsOneWidget,
        );
      },
    );

    test(
      '8. Provisioned admin lifecycle: forced password change, expired temp password, revocation, brute-force lockout, and Ask Navigator RAG check',
      () async {
        final auth = AuthController.forTesting();
        addTearDown(auth.dispose);

        // (a) Provisioned admin signs in with temporary password -> needsPasswordChange
        final errLogin = await auth.signIn(
          'admin@campus.edu',
          'TempAdmin#2026!Xy9',
          adminPortal: true,
        );
        expect(errLogin, isNull);
        expect(auth.status, equals(AuthStatus.needsPasswordChange));
        // While mustChangePassword is true, isAdmin is FALSE (admin writes blocked)
        expect(auth.isAdmin, isFalse);

        // (b) Re-using temporary password or weak password (<10 chars) is rejected
        final errSame = await auth.changeInitialPassword('TempAdmin#2026!Xy9');
        expect(
          errSame,
          equals('New password must be different from your temporary password.'),
        );
        expect(auth.status, equals(AuthStatus.needsPasswordChange));

        final errShort = await auth.changeInitialPassword('Short1!');
        expect(
          errShort,
          equals('New password must be at least 10 characters long.'),
        );

        // (c) Setting a strong new password unlocks signedIn and isAdmin = true
        final errChange =
            await auth.changeInitialPassword('NewVerifiedAdmin#2026!');
        expect(errChange, isNull);
        expect(auth.status, equals(AuthStatus.signedIn));
        expect(auth.user?.mustChangePassword, isFalse);
        expect(auth.isAdmin, isTrue);

        // (d) Revocation: when support revokes the admin, recheckProfileOnResume signs out immediately
        auth.registerFakeAccountForTest(
          email: 'admin@campus.edu',
          password: 'NewVerifiedAdmin#2026!',
          profile: auth.user!.copyWith(role: UserRole.user, isActive: false),
        );
        await auth.recheckProfileOnResume();
        expect(auth.status, equals(AuthStatus.signedOut));
        expect(auth.isAdmin, isFalse);

        // (e) Expired temporary credentials rejected on sign-in
        auth.registerFakeAccountForTest(
          email: 'expired.admin@campus.edu',
          password: 'ExpiredTempPassword#2026',
          profile: AppUser(
            id: 'usr-expired-admin',
            email: 'expired.admin@campus.edu',
            fullName: 'Expired Admin',
            role: UserRole.admin,
            mustChangePassword: true,
            tempExpiresAt:
                DateTime.now().toUtc().subtract(const Duration(hours: 1)),
          ),
        );
        final errExpired = await auth.signIn(
          'expired.admin@campus.edu',
          'ExpiredTempPassword#2026',
          adminPortal: true,
        );
        expect(
          errExpired,
          equals(
            'Temporary admin credentials have expired. Please contact support.',
          ),
        );
        expect(auth.status, equals(AuthStatus.signedOut));

        // (f) Brute-force lockout after 5 failures on Admin tab
        auth.resetAdminLockoutForTest();
        for (int i = 0; i < 5; i++) {
          await auth.signIn(
            'active.admin@campus.edu',
            'WrongPassword$i',
            adminPortal: true,
          );
        }
        expect(auth.isAdminLockedOut, isTrue);
        final lockedErr = await auth.signIn(
          'active.admin@campus.edu',
          'StrongAdminPassword#2026',
          adminPortal: true,
        );
        expect(lockedErr, contains('Too many failed admin sign-in attempts'));

        // (g) Ask Navigator RAG response for "Can I register as an admin?"
        final rag = FakeSeedData.answerFromLocalKnowledge(
          'Can I register as an admin?',
          isAdmin: false,
        );
        expect(rag.answer, contains('cannot self-register as an Admin'));
        expect(rag.answer, contains('raastasupport2026@gmail.com'));
        expect(rag.answer.toLowerCase(), isNot(contains('provision_admin')));
      },
    );

    testWidgets(
      '9. Overflow matrix: Welcome, Sign in (both modes), Sign up, Register University & Request form across 320x568, 360x640, 412x915, and 768x1024 at 1.0x and 1.3x text scale',
      (tester) async {
        const sizes = <Size>[
          Size(320, 568),
          Size(360, 640),
          Size(412, 915),
          Size(768, 1024),
        ];
        const scales = <double>[1.0, 1.3];

        for (final size in sizes) {
          for (final scale in scales) {
            _configureTestView(tester, size: size, textScale: scale);
            final auth = AuthController.forTesting();

            await tester.pumpWidget(
              _wrapWithProviders(
                auth: auth,
                child: MaterialApp(home: AuthFlowScreen(key: UniqueKey())),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Welcome overflow at $size @ ${scale}x',
            );

            // Navigate to Sign In (User mode)
            await tester.ensureVisible(
              find.byKey(const Key('welcome_login_btn')),
            );
            await tester.tap(find.byKey(const Key('welcome_login_btn')));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Sign In (User) overflow at $size @ ${scale}x',
            );

            // Switch to Sign In (Admin mode)
            await tester.ensureVisible(
              find.byKey(const Key('role_tab_admin')),
            );
            await tester.tap(find.byKey(const Key('role_tab_admin')));
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Sign In (Admin) overflow at $size @ ${scale}x',
            );

            // Switch back to User mode -> Create account
            await tester.tap(find.byKey(const Key('role_tab_user')));
            await tester.pumpAndSettle();
            await tester.ensureVisible(
              find.byKey(const Key('login_create_account_link')),
            );
            await tester.tap(
              find.byKey(const Key('login_create_account_link')),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Sign Up overflow at $size @ ${scale}x',
            );

            // Open Register University from Sign Up link
            await tester.ensureVisible(
              find.byKey(const Key('signup_register_uni_link')),
            );
            await tester.tap(
              find.byKey(const Key('signup_register_uni_link')),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Register University overflow at $size @ ${scale}x',
            );

            // Open Request Access Form
            await tester.ensureVisible(
              find.byKey(const Key('register_uni_open_form_btn')),
            );
            await tester.tap(
              find.byKey(const Key('register_uni_open_form_btn')),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Request Access Form overflow at $size @ ${scale}x',
            );

            auth.dispose();
          }
        }
      },
    );
  });
}
