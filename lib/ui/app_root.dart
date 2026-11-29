import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../state/controllers.dart';
import 'auth/auth_flow_screen.dart';
import 'intro/intro_screen.dart';
import 'screens/admin_screens.dart';
import 'screens/driver_screens.dart';
import 'screens/user_screens.dart';
import 'theme/campus_theme.dart';

/// Root application widget integrating:
/// - Teammate 2's Intro Splash (`lib/ui/intro/intro_screen.dart`) & Campus Explorer animations
/// - Secure Auth Entry Flow (`WelcomeScreen`, `AuthFlowScreen`, `RegisterUniversityScreen`,
///   `ForcedPasswordChangeScreen`, `AdminMfaScreen`)
/// - Role-based User (`UserShellScreen`) & Admin (`AdminShellScreen`) experiences
/// - Session hygiene check on app resume (`recheckProfileOnResume`).
class AppRoot extends StatefulWidget {
  const AppRoot({
    super.key,
    this.skipIntro = false,
  });

  final bool skipIntro;

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> with WidgetsBindingObserver {
  late bool _introDone = widget.skipIntro;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      try {
        context.read<AuthController>().recheckProfileOnResume();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final shouldShowIntro =
        !_introDone && auth.status != AuthStatus.signedIn;

    return ChangeNotifierProvider<UiPreferencesController>(
      create: (_) => UiPreferencesController(),
      child: Consumer<UiPreferencesController>(
        builder: (context, prefs, _) {
          return MaterialApp(
            title: AppTerms.appName,
            debugShowCheckedModeBanner: false,
            theme: CampusTheme.light(),
            darkTheme: CampusTheme.dark(),
            themeMode: prefs.isDark ? ThemeMode.dark : ThemeMode.light,
            home: shouldShowIntro
                ? IntroScreen(
                    onFinished: () {
                      if (mounted) {
                        setState(() => _introDone = true);
                      }
                    },
                  )
                : const _RoleRouterShell(),
          );
        },
      ),
    );
  }
}

class _RoleRouterShell extends StatelessWidget {
  const _RoleRouterShell();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();

    switch (auth.status) {
      case AuthStatus.unknown:
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: CampusColors.primaryCtaGradient,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  SizedBox(
                    width: 72,
                    height: 82,
                    child: CustomPaint(painter: CampusLogoPainter()),
                  ),
                  const SizedBox(height: 18),
                  const CircularProgressIndicator(color: Colors.white),
                ],
              ),
            ),
          ),
        );
      case AuthStatus.signedOut:
        return const AuthFlowScreen();
      case AuthStatus.needsOnboarding:
        return const StudentOnboardingWizardScreen();
      case AuthStatus.needsPasswordChange:
        return const ForcedPasswordChangeScreen();
      case AuthStatus.needsMfaEnroll:
        return const AdminMfaScreen(isEnrollment: true);
      case AuthStatus.needsMfaVerify:
        return const AdminMfaScreen(isEnrollment: false);
      case AuthStatus.signedIn:
        if (auth.isAdmin) {
          return const AdminShellScreen();
        }
        if (auth.isDriver) {
          return const DriverShellScreen();
        }
        return const UserShellScreen();
    }
  }
}
