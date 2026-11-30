import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants.dart';
import '../../state/controllers.dart';
import '../intro/widgets/pastel_wave_backdrop.dart';
import '../theme/campus_theme.dart';
import 'register_university_screen.dart';
import 'welcome_screen.dart';
import 'widgets/auth_components.dart';

export 'student_onboarding_screen.dart';

enum AuthEntryView {
  welcome,
  login,
  signUp,
  resetPassword,
  registerUniversity,
}

/// Complete, secure Auth Entry Flow (`lib/ui/auth/auth_flow_screen.dart`)
/// built on Teammate 2's animations (`PastelWaveBackdrop`, `CampusExplorerIllustration`,
/// `RoleSelectorPill`, `ShakeOnTrigger`, `PasswordStrengthBar`) and the
/// Secure Admin Provisioning architecture:
/// - Welcome -> Sign in / Create account / Register your university
/// - Sign in: User | Admin segmented control (persisted in SharedPreferences for UX only)
/// - Sign up: USER ONLY ("Account type: User" chip, zero role selector)
/// - Register University: 19-item Requirements Checklist, User Agreement & Terms,
///   support email (`raastasupport2026@gmail.com`), Request Access Form, and
///   direct support tiles (Email, WhatsApp, Call).
class AuthFlowScreen extends StatefulWidget {
  const AuthFlowScreen({
    super.key,
    this.initialView = AuthEntryView.welcome,
  });

  final AuthEntryView initialView;

  @override
  State<AuthFlowScreen> createState() => _AuthFlowScreenState();
}

class _AuthFlowScreenState extends State<AuthFlowScreen> {
  static const String _kPrefLastSignInRoleIsAdmin = 'auth_last_signin_admin';

  late AuthEntryView _view = widget.initialView;
  UserRole _selectedRole = UserRole.user;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _resetEmailCtrl = TextEditingController();

  // UniBus Student Phone + OTP & Driver Login ID controllers
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _driverLoginIdCtrl = TextEditingController();
  String _selectedCountryCode = kDefaultCountryCode;
  final bool _studentUseEmail = false;
  bool _otpCodeSent = false;

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _rememberMe = true;
  bool _agreedTerms = true;
  bool _resetSent = false;
  String? _localError;
  int _errorShakeCount = 0;

  @override
  void initState() {
    super.initState();
    _loadRememberedRoleChoice();
  }

  Future<void> _loadRememberedRoleChoice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final wasAdmin = prefs.getBool(_kPrefLastSignInRoleIsAdmin) ?? false;
      if (mounted && wasAdmin) {
        setState(() {
          _selectedRole = UserRole.admin;
        });
      }
    } catch (_) {}
  }

  Future<void> _persistRoleChoice(UserRole role) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(
        _kPrefLastSignInRoleIsAdmin,
        role == UserRole.admin,
      );
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _resetEmailCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _driverLoginIdCtrl.dispose();
    super.dispose();
  }

  void _clearErrors() {
    context.read<AuthController>().clearError();
    if (_localError != null) {
      setState(() => _localError = null);
    }
  }

  void _switchView(AuthEntryView next, {UserRole? forceRole}) {
    _clearErrors();
    setState(() {
      _view = next;
      if (forceRole != null) {
        _selectedRole = forceRole;
        _persistRoleChoice(forceRole);
      }
      // Sign up is strictly USER ONLY
      if (next == AuthEntryView.signUp) {
        _selectedRole = UserRole.user;
      }
      if (next != AuthEntryView.resetPassword) {
        _resetSent = false;
      }
      if (next == AuthEntryView.resetPassword && _emailCtrl.text.isNotEmpty) {
        _resetEmailCtrl.text = _emailCtrl.text.trim();
      }
    });
  }

  void _onRoleChanged(UserRole role) {
    if (_selectedRole == role) return;
    _clearErrors();
    setState(() => _selectedRole = role);
    _persistRoleChoice(role);
  }

  Future<void> _submitLogin() async {
    _clearErrors();
    final auth = context.read<AuthController>();
    auth.setKeepMeSignedIn(_rememberMe);

    if (_selectedRole == UserRole.driver) {
      UniBusController? unibus;
      try {
        unibus = context.read<UniBusController>();
      } catch (_) {}
      final err = await auth.signInDriver(
        _driverLoginIdCtrl.text,
        _passwordCtrl.text,
        unibusController: unibus,
      );
      if (err != null && mounted) {
        setState(() => _errorShakeCount++);
      }
      return;
    }

    if (_selectedRole == UserRole.user && !_studentUseEmail && _emailCtrl.text.trim().isEmpty) {
      await _submitStudentPhoneOtp(isNewStudent: false);
      return;
    }

    final err = await auth.signIn(
      _emailCtrl.text,
      _passwordCtrl.text,
      adminPortal: _selectedRole == UserRole.admin,
    );
    if (err != null && mounted) {
      setState(() => _errorShakeCount++);
    }
  }

  Future<void> _submitStudentPhoneOtp({required bool isNewStudent}) async {
    _clearErrors();
    final auth = context.read<AuthController>();
    auth.setKeepMeSignedIn(_rememberMe);

    if (!_otpCodeSent) {
      final err = await auth.requestStudentOtp(
        _phoneCtrl.text,
        countryCode: _selectedCountryCode,
      );
      if (!mounted) return;
      if (err != null) {
        setState(() => _errorShakeCount++);
      } else {
        setState(() => _otpCodeSent = true);
        if (auth.lastGeneratedWhatsAppOtp != null) {
          _otpCtrl.text = auth.lastGeneratedWhatsAppOtp!;
        }
      }
      return;
    }

    final err = await auth.verifyStudentOtp(
      _otpCtrl.text,
      isNewStudent: isNewStudent,
    );
    if (err != null && mounted) {
      setState(() => _errorShakeCount++);
    }
  }

  Future<void> _submitSignUp() async {
    _clearErrors();
    if (_confirmPasswordCtrl.text != _passwordCtrl.text) {
      setState(() {
        _localError = 'Passwords do not match.';
        _errorShakeCount++;
      });
      return;
    }
    if (!_agreedTerms) {
      setState(() {
        _localError = 'Please agree to the Terms & Conditions to continue.';
        _errorShakeCount++;
      });
      return;
    }
    final auth = context.read<AuthController>();
    final err = await auth.signUp(
      _nameCtrl.text,
      _emailCtrl.text,
      _passwordCtrl.text,
    );
    if (err != null && mounted) {
      setState(() => _errorShakeCount++);
    }
  }

  Future<void> _submitGoogle() async {
    _clearErrors();
    final auth = context.read<AuthController>();
    final err = await auth.signInWithGoogle();
    if (err != null && mounted) {
      setState(() => _errorShakeCount++);
    }
  }

  Future<void> _submitResetPassword() async {
    _clearErrors();
    final auth = context.read<AuthController>();
    final err = await auth.resetPassword(_resetEmailCtrl.text);
    if (!mounted) return;
    if (err != null) {
      setState(() => _errorShakeCount++);
    } else {
      setState(() => _resetSent = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    if (_view == AuthEntryView.registerUniversity) {
      return RegisterUniversityScreen(
        onBackToWelcome: () => _switchView(AuthEntryView.welcome),
        onSignInAsAdmin: () => _switchView(
          AuthEntryView.login,
          forceRole: UserRole.admin,
        ),
      );
    }

    final activeRole = _view == AuthEntryView.welcome ||
            _view == AuthEntryView.signUp
        ? UserRole.user
        : _selectedRole;

    return Scaffold(
      backgroundColor: CampusColors.lightSurface,
      resizeToAvoidBottomInset: true,
      body: PastelWaveBackdrop(
        role: activeRole,
        waveHeightFraction: _view == AuthEntryView.welcome ? 0.48 : 0.30,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 600;
            final content = AnimatedSwitcher(
              duration:
                  reduceMotion ? Duration.zero : const Duration(milliseconds: 200),
              reverseDuration:
                  reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
              switchInCurve: CampusMotion.enterCurve,
              switchOutCurve: CampusMotion.exitCurve,
              child: switch (_view) {
                AuthEntryView.welcome => WelcomeScreen(
                    key: const ValueKey('welcome'),
                    maxHeight: constraints.maxHeight,
                    onSignIn: () => _switchView(AuthEntryView.login),
                    onCreateAccount: () => _switchView(AuthEntryView.signUp),
                    onRegisterUniversity: () =>
                        _switchView(AuthEntryView.registerUniversity),
                    onContinueAsVisitor: () => auth.continueAsVisitor(),
                  ),
                AuthEntryView.login => _SheetAuthScaffold(
                    key: const ValueKey('login'),
                    role: _selectedRole,
                    isWide: isWide,
                    onBack: () => _switchView(AuthEntryView.welcome),
                    child: _buildLoginSheet(context, auth, reduceMotion),
                  ),
                AuthEntryView.signUp => _SheetAuthScaffold(
                    key: const ValueKey('signUp'),
                    role: UserRole.user,
                    isWide: isWide,
                    onBack: () => _switchView(AuthEntryView.welcome),
                    child: _buildSignUpSheet(context, auth),
                  ),
                AuthEntryView.resetPassword => _SheetAuthScaffold(
                    key: const ValueKey('resetPassword'),
                    role: _selectedRole,
                    isWide: isWide,
                    onBack: () => _switchView(AuthEntryView.login),
                    child: _buildResetSheet(context, auth),
                  ),
                AuthEntryView.registerUniversity => const SizedBox.shrink(),
              },
            );

            if (!isWide) return content;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: content,
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildLoginSheet(
    BuildContext context,
    AuthController auth,
    bool reduceMotion,
  ) {
    final isAdmin = _selectedRole == UserRole.admin;
    final isDriver = _selectedRole == UserRole.driver;
    final accent = CampusColors.roleAccent(_selectedRole);
    final activeError = _localError ?? auth.error;
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 200);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Sign in',
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontSize: 26,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          isAdmin
              ? 'Sign in with your verified university admin credentials.'
              : (isDriver
                  ? 'Sign in with your Admin-assigned Driver Login ID & password.'
                  : 'Track your assigned university bus with live stop-by-stop ETAs.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        RoleSelectorPill(
          selectedRole: _selectedRole,
          onChanged: _onRoleChanged,
        ),
        _buildErrorBanner(activeError),
        const SizedBox(height: 16),
        if (isDriver) ...<Widget>[
          LabeledInputField(
            fieldKey: const Key('login_driver_id_field'),
            label: 'Driver Login ID',
            hintText: 'tariq.bus12',
            icon: Icons.badge_outlined,
            controller: _driverLoginIdCtrl,
            accentColor: accent,
            keyboardType: TextInputType.text,
            textInputAction: TextInputAction.next,
            helperText: 'Demo Driver IDs: tariq.bus12, sajjad.bus7b, abbas.bus3a',
            onChanged: (_) => _clearErrors(),
          ),
          const SizedBox(height: 14),
          LabeledInputField(
            fieldKey: const Key('login_password_field'),
            label: 'Password',
            hintText: 'Enter your assigned driver password',
            icon: Icons.lock_outline_rounded,
            controller: _passwordCtrl,
            accentColor: accent,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onChanged: (_) => _clearErrors(),
            onSubmitted: (_) => _submitLogin(),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              tooltip: _obscurePassword ? 'Show password' : 'Hide password',
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 20,
                color: CampusColors.blueSlate,
              ),
            ),
          ),
        ] else ...<Widget>[
          if (!isAdmin) ...<Widget>[
            // Quick Student Phone + 6-digit OTP verification card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CampusColors.lavenderVeil.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: CampusColors.amethyst.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.chat_rounded,
                        size: 16,
                        color: CampusColors.success,
                      ),
                      const SizedBox(width: 5),
                      const Expanded(
                        child: Text(
                          'WhatsApp OTP',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: CampusColors.spaceIndigo,
                          ),
                        ),
                      ),
                      DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          key: const Key('student_country_picker'),
                          value: _selectedCountryCode,
                          isDense: true,
                          items: kAllowedCountryCodes
                              .map(
                                (cc) => DropdownMenuItem<String>(
                                  value: cc,
                                  child: Text(
                                    cc,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setState(() => _selectedCountryCode = v);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LabeledInputField(
                    fieldKey: const Key('login_phone_field'),
                    label: 'WhatsApp mobile number',
                    hintText: '0300 1234567',
                    icon: Icons.phone_android_rounded,
                    controller: _phoneCtrl,
                    accentColor: accent,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => _clearErrors(),
                  ),
                  if (_otpCodeSent) ...<Widget>[
                    const SizedBox(height: 10),
                    LabeledInputField(
                      fieldKey: const Key('login_otp_field'),
                      label: '6-digit WhatsApp OTP code',
                      hintText: 'Enter 6-digit code sent via WhatsApp',
                      icon: Icons.pin_outlined,
                      controller: _otpCtrl,
                      accentColor: accent,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      onChanged: (_) => _clearErrors(),
                    ),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    key: const Key('login_phone_otp_btn'),
                    onPressed: auth.busy
                        ? null
                        : () => _submitStudentPhoneOtp(
                              isNewStudent: false,
                            ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(88, 44),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    icon: Icon(
                      _otpCodeSent
                          ? Icons.verified_outlined
                          : Icons.chat_rounded,
                      size: 16,
                      color: CampusColors.success,
                    ),
                    label: Text(
                      _otpCodeSent ? 'Verify WhatsApp OTP' : 'Send OTP via WhatsApp',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_otpCodeSent)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        key: const Key('login_otp_onboarding_btn'),
                        onPressed: auth.busy
                            ? null
                            : () => _submitStudentPhoneOtp(
                                  isNewStudent: true,
                                ),
                        child: const Text(
                          'New Student Setup',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          LabeledInputField(
            fieldKey: const Key('login_email_field'),
            label: isAdmin ? 'Official email' : 'Email',
            hintText: isAdmin
                ? 'focal.person@university.edu.pk'
                : 'ayesha.malik@university.edu.pk',
            icon: Icons.mail_outline_rounded,
            controller: _emailCtrl,
            accentColor: accent,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.username, AutofillHints.email],
            onChanged: (_) => _clearErrors(),
          ),
          const SizedBox(height: 14),
          LabeledInputField(
            fieldKey: const Key('login_password_field'),
            label: 'Password',
            hintText: 'Enter your password',
            icon: Icons.lock_outline_rounded,
            controller: _passwordCtrl,
            accentColor: accent,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.password],
            onChanged: (_) => _clearErrors(),
            onSubmitted: (_) => _submitLogin(),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
              tooltip: _obscurePassword ? 'Show password' : 'Hide password',
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 20,
                color: CampusColors.blueSlate,
              ),
            ),
          ),
        ],
        const SizedBox(height: 6),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: <Widget>[
            InkWell(
              onTap: () => setState(() => _rememberMe = !_rememberMe),
              borderRadius: BorderRadius.circular(8),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: Checkbox(
                        key: const Key('keep_me_signed_in_checkbox'),
                        value: _rememberMe,
                        onChanged: (v) =>
                            setState(() => _rememberMe = v ?? true),
                        activeColor: accent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        side: const BorderSide(
                          color: CampusColors.paleOak,
                          width: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Flexible(
                      child: Text(
                        'Keep me signed in',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: CampusColors.spaceIndigo,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (!isDriver)
              TextButton(
                onPressed: () => isAdmin
                    ? _switchView(AuthEntryView.registerUniversity)
                    : _switchView(AuthEntryView.resetPassword),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  foregroundColor: accent,
                ),
                child: Text(
                  isAdmin
                      ? 'Contact support to reset admin credentials'
                      : 'Forgot password?',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        AuthGradientPillButton(
          key: const Key('login_submit_button'),
          label: isAdmin
              ? 'Sign in as Admin'
              : (isDriver ? 'Sign in as Driver' : 'Sign in'),
          loadingLabel: 'Signing in…',
          role: _selectedRole,
          loading: auth.busy,
          onPressed: _submitLogin,
        ),
        AnimatedSwitcher(
          duration: animDuration,
          child: isDriver
              ? Padding(
                  key: const ValueKey('driver_login_extras'),
                  padding: const EdgeInsets.only(top: 14),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: CampusColors.lavenderVeil.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(
                          Icons.lock_person_outlined,
                          size: 18,
                          color: CampusColors.spaceIndigo,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Driver credentials are created and controlled exclusively by your University Transport Admin.',
                            style: TextStyle(
                              fontSize: 12,
                              color: CampusColors.spaceIndigo,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : (!isAdmin
                  ? Column(
                      key: const ValueKey('user_login_extras'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 16),
                        _buildDividerLabel('or'),
                        const SizedBox(height: 14),
                        GoogleAuthButton(
                          key: const Key('login_google_button'),
                          label: 'Continue with Google',
                          loading: auth.busy,
                          onPressed: _submitGoogle,
                        ),
                        const SizedBox(height: 14),
                        _buildFooterSwitch(
                          prompt: 'New here?',
                          actionLabel: 'Create account',
                          actionKey: const Key('login_create_account_link'),
                          accent: accent,
                          onTap: () => _switchView(AuthEntryView.signUp),
                        ),
                      ],
                    )
                  : Column(
                      key: const ValueKey('admin_login_extras'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const SizedBox(height: 16),
                        Container(
                          key: const Key('admin_provisioned_info_banner'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color:
                                CampusColors.deepNavy.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  CampusColors.deepNavy.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 18,
                                    color: CampusColors.deepNavy,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Admin accounts are issued by our support team after verification.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        height: 1.35,
                                        color: CampusColors.deepNavy,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  key: const Key('login_register_uni_link'),
                                  onPressed: () => _switchView(
                                    AuthEntryView.registerUniversity,
                                  ),
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(80, 44),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                    foregroundColor: CampusColors.amethyst,
                                  ),
                                  child: const Text(
                                    'Register your university',
                                    textAlign: TextAlign.right,
                                    style: TextStyle(
                                      fontSize: 12.0,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )),
        ),
      ],
    );
  }

  /// USER-ONLY Sign-Up Sheet:
  /// - Read-only chip at the top: "Account type: User"
  /// - NO role selector, NO admin option anywhere
  /// - Footer: "Already have an account? Sign in" + "University admin? Register your university"
  Widget _buildSignUpSheet(BuildContext context, AuthController auth) {
    const accent = CampusColors.amethyst;
    final activeError = _localError ?? auth.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Read-only "Account type: User" chip at the top
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            key: const Key('signup_account_type_chip'),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: CampusColors.lavenderVeil,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: CampusColors.amethyst.withValues(alpha: 0.30),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  Icons.person_outline_rounded,
                  size: 15,
                  color: CampusColors.spaceIndigo,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Account type: User',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: CampusColors.spaceIndigo,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Create account',
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontSize: 26,
              ),
        ),
        const SizedBox(height: 4),
        Text(
          'Create a student or visitor account to save locations and contact campus admins.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        _buildErrorBanner(activeError),
        const SizedBox(height: 16),
        LabeledInputField(
          fieldKey: const Key('signup_name_field'),
          label: 'Full name',
          hintText: 'Ayesha Malik',
          icon: Icons.person_outline_rounded,
          controller: _nameCtrl,
          accentColor: accent,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.name],
          onChanged: (_) => _clearErrors(),
        ),
        const SizedBox(height: 12),
        LabeledInputField(
          fieldKey: const Key('signup_email_field'),
          label: 'Email',
          hintText: 'ayesha.malik@university.edu.pk',
          icon: Icons.mail_outline_rounded,
          controller: _emailCtrl,
          accentColor: accent,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.email],
          onChanged: (_) => _clearErrors(),
        ),
        const SizedBox(height: 12),
        LabeledInputField(
          fieldKey: const Key('signup_password_field'),
          label: 'Password',
          hintText: 'At least 6 characters',
          icon: Icons.lock_outline_rounded,
          controller: _passwordCtrl,
          accentColor: accent,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.next,
          autofillHints: const <String>[AutofillHints.newPassword],
          helperText: 'Use 6+ characters with a number and letter',
          onChanged: (_) {
            _clearErrors();
            setState(() {});
          },
          suffixIcon: IconButton(
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
            tooltip: _obscurePassword ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: CampusColors.blueSlate,
            ),
          ),
        ),
        PasswordStrengthBar(password: _passwordCtrl.text),
        const SizedBox(height: 12),
        LabeledInputField(
          fieldKey: const Key('signup_confirm_password_field'),
          label: 'Confirm password',
          hintText: 'Re-enter password',
          icon: Icons.lock_reset_rounded,
          controller: _confirmPasswordCtrl,
          accentColor: accent,
          obscureText: _obscureConfirm,
          textInputAction: TextInputAction.done,
          autofillHints: const <String>[AutofillHints.newPassword],
          onChanged: (_) => _clearErrors(),
          onSubmitted: (_) => _submitSignUp(),
          suffixIcon: IconButton(
            onPressed: () =>
                setState(() => _obscureConfirm = !_obscureConfirm),
            tooltip: _obscureConfirm ? 'Show password' : 'Hide password',
            icon: Icon(
              _obscureConfirm
                  ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined,
              size: 20,
              color: CampusColors.blueSlate,
            ),
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () => setState(() => _agreedTerms = !_agreedTerms),
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _agreedTerms,
                    onChanged: (v) => setState(() => _agreedTerms = v ?? true),
                    activeColor: accent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    side: const BorderSide(
                      color: CampusColors.paleOak,
                      width: 1.5,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'I agree to the Campus Navigator Terms & Conditions',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: CampusColors.spaceIndigo,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        AuthGradientPillButton(
          key: const Key('signup_submit_button'),
          label: 'Create account',
          loadingLabel: 'Creating account…',
          role: UserRole.user,
          loading: auth.busy,
          onPressed: _submitSignUp,
        ),
        const SizedBox(height: 14),
        _buildDividerLabel('or'),
        const SizedBox(height: 12),
        GoogleAuthButton(
          key: const Key('signup_google_button'),
          label: 'Continue with Google',
          loading: auth.busy,
          onPressed: _submitGoogle,
        ),
        const SizedBox(height: 12),
        _buildFooterSwitch(
          prompt: 'Already have an account?',
          actionLabel: 'Sign in',
          actionKey: const Key('signup_signin_link'),
          accent: accent,
          onTap: () => _switchView(AuthEntryView.login),
        ),
        Center(
          child: TextButton(
            key: const Key('signup_register_uni_link'),
            onPressed: () => _switchView(AuthEntryView.registerUniversity),
            style: TextButton.styleFrom(
              minimumSize: const Size(140, 48),
              foregroundColor: CampusColors.deepNavy,
            ),
            child: const Text(
              'University admin? Register your university',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResetSheet(BuildContext context, AuthController auth) {
    final accent = CampusColors.roleAccent(_selectedRole);
    final activeError = _localError ?? auth.error;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Reset your password',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontSize: 25,
              ),
        ),
        const SizedBox(height: 6),
        Text(
          "Enter the email linked to your account and we'll send a reset link.",
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 22),
        AnimatedSwitcher(
          duration: CampusMotion.surfaceEnter,
          child: _resetSent
              ? Container(
                  key: const ValueKey('reset_success'),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: CampusColors.successSoftBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: CampusColors.success.withValues(alpha: 0.30),
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      const Icon(
                        Icons.mark_email_read_outlined,
                        color: CampusColors.success,
                        size: 40,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Reset link sent!',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: CampusColors.success,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'If an account exists for ${_resetEmailCtrl.text.trim()}, instructions to set a new password have been sent.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 18),
                      AuthGradientPillButton(
                        label: 'Back to Sign in',
                        role: _selectedRole,
                        onPressed: () => _switchView(AuthEntryView.login),
                      ),
                    ],
                  ),
                )
              : Column(
                  key: const ValueKey('reset_form'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    LabeledInputField(
                      fieldKey: const Key('reset_email_field'),
                      label: 'Email',
                      hintText: 'ayesha.malik@university.edu.pk',
                      icon: Icons.mail_outline_rounded,
                      controller: _resetEmailCtrl,
                      accentColor: accent,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => _clearErrors(),
                      onSubmitted: (_) => _submitResetPassword(),
                    ),
                    _buildErrorBanner(activeError),
                    const SizedBox(height: 18),
                    AuthGradientPillButton(
                      key: const Key('reset_submit_button'),
                      label: 'Send reset link',
                      loadingLabel: 'Sending link…',
                      role: _selectedRole,
                      loading: auth.busy,
                      onPressed: _submitResetPassword,
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 16),
        _buildFooterSwitch(
          prompt: 'Remembered your password?',
          actionLabel: 'Sign in',
          accent: accent,
          onTap: () => _switchView(AuthEntryView.login),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(String? error) {
    if (error == null || error.isEmpty) {
      return const SizedBox.shrink();
    }
    return ShakeOnTrigger(
      trigger: _errorShakeCount,
      child: Container(
        key: const Key('auth_error_banner'),
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: CampusColors.error,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: <Widget>[
            const Icon(
              Icons.error_outline_rounded,
              size: 19,
              color: Colors.white,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                error,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDividerLabel(String text) {
    return Row(
      children: <Widget>[
        const Expanded(
          child: Divider(color: CampusColors.paleOak, thickness: 1),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: CampusColors.blueSlate,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const Expanded(
          child: Divider(color: CampusColors.paleOak, thickness: 1),
        ),
      ],
    );
  }

  Widget _buildFooterSwitch({
    required String prompt,
    required String actionLabel,
    required Color accent,
    required VoidCallback onTap,
    Key? actionKey,
  }) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        Text(
          prompt,
          style: const TextStyle(
            fontSize: 13.5,
            color: CampusColors.blueSlate,
          ),
        ),
        TextButton(
          key: actionKey,
          onPressed: onTap,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            foregroundColor: accent,
          ),
          child: Text(
            actionLabel,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _SheetAuthScaffold extends StatelessWidget {
  const _SheetAuthScaffold({
    super.key,
    required this.role,
    required this.isWide,
    required this.onBack,
    required this.child,
  });

  final UserRole role;
  final bool isWide;
  final VoidCallback onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isLandscape = screenHeight < 480;
    final headerSpacer =
        isLandscape ? 2.0 : (screenHeight * 0.025).clamp(4.0, 22.0);
    final showCardMargin = isWide && !isLandscape;

    return SafeArea(
      bottom: false,
      child: Column(
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(
              10,
              isLandscape ? 2 : 6,
              16,
              isLandscape ? 2 : 4,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                TextButton.icon(
                  key: const Key('auth_back_button'),
                  onPressed: onBack,
                  style: TextButton.styleFrom(
                    minimumSize: const Size(76, 44),
                    foregroundColor: CampusColors.spaceIndigo,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 22),
                  label: const Text(
                    'Back',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Flexible(
                  child: RoleBadgeChip(role: role, frosted: true),
                ),
              ],
            ),
          ),
          SizedBox(height: headerSpacer),
          Expanded(
            child: Container(
              width: double.infinity,
              margin: showCardMargin
                  ? const EdgeInsets.only(bottom: 24)
                  : EdgeInsets.zero,
              decoration: BoxDecoration(
                color: CampusColors.lightSurface,
                borderRadius: showCardMargin
                    ? BorderRadius.circular(28)
                    : const BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: CampusColors.ambientShadow(0.12),
                    blurRadius: 24,
                    offset: const Offset(0, -6),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: showCardMargin
                    ? BorderRadius.circular(28)
                    : const BorderRadius.vertical(top: Radius.circular(28)),
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    isLandscape ? 16 : 22,
                    20,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Forced "Set your new password" screen (`ForcedPasswordChangeScreen`) shown
/// when `auth.status == AuthStatus.needsPasswordChange` before any admin screen.
class ForcedPasswordChangeScreen extends StatefulWidget {
  const ForcedPasswordChangeScreen({super.key});

  @override
  State<ForcedPasswordChangeScreen> createState() =>
      _ForcedPasswordChangeScreenState();
}

class _ForcedPasswordChangeScreenState
    extends State<ForcedPasswordChangeScreen> {
  final _newPasswordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  String? _localError;

  @override
  void dispose() {
    _newPasswordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _localError = null);
    final auth = context.read<AuthController>();
    auth.clearError();

    final pwd = _newPasswordCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();
    if (pwd != confirm) {
      setState(() => _localError = 'Passwords do not match.');
      return;
    }

    final err = await auth.changeInitialPassword(pwd);
    if (err != null && mounted) {
      setState(() => _localError = err);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final activeError = _localError ?? auth.error;

    return Scaffold(
      backgroundColor: CampusColors.lightSurface,
      body: PastelWaveBackdrop(
        role: UserRole.admin,
        waveHeightFraction: 0.30,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: CampusColors.surfaceCard,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: CampusColors.ambientShadow(0.14),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: RoleBadgeChip(role: UserRole.admin),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Set your new password',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontSize: 22),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'For campus security, you must replace your temporary password before accessing the Admin dashboard.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      LabeledInputField(
                        fieldKey: const Key('forced_new_password_field'),
                        label: 'New password (min 10 characters)',
                        hintText: 'Include uppercase, lowercase, number/symbol',
                        icon: Icons.lock_outline_rounded,
                        controller: _newPasswordCtrl,
                        accentColor: CampusColors.deepNavy,
                        obscureText: _obscureNew,
                        textInputAction: TextInputAction.next,
                        autofillHints: const <String>[AutofillHints.newPassword],
                        onChanged: (_) => setState(() => _localError = null),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscureNew = !_obscureNew),
                          icon: Icon(
                            _obscureNew
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                      PasswordStrengthBar(password: _newPasswordCtrl.text),
                      const SizedBox(height: 12),
                      LabeledInputField(
                        fieldKey: const Key('forced_confirm_password_field'),
                        label: 'Confirm new password',
                        hintText: 'Re-enter your new password',
                        icon: Icons.lock_reset_rounded,
                        controller: _confirmCtrl,
                        accentColor: CampusColors.deepNavy,
                        obscureText: _obscureConfirm,
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() => _localError = null),
                        onSubmitted: (_) => _submit(),
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                      if (activeError != null && activeError.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        Container(
                          key: const Key('forced_pwd_error_banner'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: CampusColors.error,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            activeError,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      AuthGradientPillButton(
                        key: const Key('forced_pwd_submit_btn'),
                        label: 'Save new password',
                        loadingLabel: 'Updating password…',
                        role: UserRole.admin,
                        loading: auth.busy,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: auth.busy ? null : auth.signOut,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(96, 48),
                            foregroundColor: CampusColors.blueSlate,
                          ),
                          child: const Text('Sign out'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// P1 Admin TOTP MFA Enrollment & Verification Screen (`AdminMfaScreen`).
class AdminMfaScreen extends StatefulWidget {
  const AdminMfaScreen({
    super.key,
    required this.isEnrollment,
  });

  final bool isEnrollment;

  @override
  State<AdminMfaScreen> createState() => _AdminMfaScreenState();
}

class _AdminMfaScreenState extends State<AdminMfaScreen> {
  final _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.isEnrollment) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<AuthController>().enrollAdminMfa();
        }
      });
    }
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();

    return Scaffold(
      backgroundColor: CampusColors.lightSurface,
      body: PastelWaveBackdrop(
        role: UserRole.admin,
        waveHeightFraction: 0.30,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: CampusColors.surfaceCard,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: RoleBadgeChip(role: UserRole.admin),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.isEnrollment
                            ? 'Set up two-step verification (TOTP)'
                            : 'Two-step verification required',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(fontSize: 21),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.isEnrollment
                            ? 'Add the secret key below to your authenticator app (Google Authenticator / Authy), then enter the 6-digit code.'
                            : 'Enter the 6-digit verification code from your authenticator app.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      if (widget.isEnrollment &&
                          auth.mfaSecret != null &&
                          auth.mfaSecret!.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: CampusColors.lightSurface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: CampusColors.paleOak),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'Manual Setup Secret Key',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: CampusColors.blueSlate,
                                ),
                              ),
                              const SizedBox(height: 4),
                              SelectableText(
                                auth.mfaSecret!,
                                key: const Key('mfa_secret_text'),
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                  color: CampusColors.deepNavy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      LabeledInputField(
                        fieldKey: const Key('mfa_code_field'),
                        label: '6-digit verification code',
                        hintText: '123456',
                        icon: Icons.security_rounded,
                        controller: _codeCtrl,
                        accentColor: CampusColors.deepNavy,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) =>
                            auth.verifyAdminMfa(_codeCtrl.text),
                      ),
                      if (auth.error != null && auth.error!.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: CampusColors.error,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            auth.error!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      AuthGradientPillButton(
                        key: const Key('mfa_verify_btn'),
                        label: 'Verify & continue',
                        loadingLabel: 'Verifying…',
                        role: UserRole.admin,
                        loading: auth.busy,
                        onPressed: () => auth.verifyAdminMfa(_codeCtrl.text),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: auth.busy ? null : auth.signOut,
                          child: const Text('Sign out'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
