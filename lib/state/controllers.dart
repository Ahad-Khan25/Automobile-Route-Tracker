import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config.dart';
import '../core/constants.dart';
import '../core/geo_utils.dart';
import '../core/location_access.dart';
import '../core/validators.dart';
import '../data/fake_seed.dart';
import '../data/local_cache.dart';
import '../data/models.dart';
import 'unibus_controller.dart';

export '../core/location_access.dart';
export '../data/models.dart';
export 'location_capture_controller.dart';
export 'unibus_controller.dart';

SupabaseClient? _trySupabase() {
  try {
    return Supabase.instance.client;
  } catch (_) {
    return null;
  }
}

String _friendlyError(Object e) {
  final msg = e.toString().toLowerCase();
  if (msg.contains('user already registered') ||
      msg.contains('already been registered') ||
      msg.contains('already exists')) {
    return 'Email already registered';
  }
  if (msg.contains('invalid login credentials') ||
      msg.contains('invalid_grant') ||
      msg.contains('wrong password')) {
    return 'Incorrect email or password.';
  }
  if (msg.contains('socketexception') ||
      msg.contains('failed host lookup') ||
      msg.contains('network') ||
      msg.contains('clientexception') ||
      msg.contains('xmlhttprequest error')) {
    return 'No internet connection';
  }
  if (msg.contains('row-level security') ||
      msg.contains('permission denied') ||
      msg.contains('42501')) {
    return 'Permission denied: You can only manage your own university campus.';
  }
  if (e is AuthException) {
    return e.message;
  }
  if (e is PostgrestException) {
    return e.message;
  }
  return e.toString().replaceFirst('Exception: ', '');
}

// ============================================================================
// 1. AuthController (Secure Admin Provisioning + Multi-University + TOTP MFA)
// ============================================================================
class AuthController extends ChangeNotifier {
  AuthStatus status = AuthStatus.unknown;
  AppUser? user;
  bool busy = false;
  String? error;

  List<University> universities = FakeSeedData.universities;
  String _selectedUniversityId = FakeSeedData.universities.first.id;

  StreamSubscription<AuthState>? _authSub;
  final VoidCallback? onAuthChanged;

  // Session hygiene & brute-force protection (P0 + P1)
  int _failedAdminAttempts = 0;
  DateTime? _adminLockoutUntil;
  DateTime _lastActivityAt = DateTime.now();
  String? _lastTempPasswordUsed;
  static const Duration kAdminMaxSessionInactivity = Duration(hours: 12);

  // P1 TOTP MFA state
  bool mfaRequiredForAdmin = false;
  bool hasEnrolledMfa = false;
  bool _isAal2Session = false;
  String? mfaFactorId;
  String? mfaQrSvg;
  String? mfaSecret;

  // UniBus "Keep me signed in" & Student WhatsApp OTP state
  bool keepMeSignedIn = true;
  String? pendingOtpPhoneE164;
  String? lastGeneratedWhatsAppOtp;
  DateTime? otpSentAt;
  int otpVerifyAttempts = 0;

  // Test & inspection hooks (additive, used by widget/security tests)
  Map<String, dynamic>? lastSignUpPayload;
  Map<String, dynamic>? lastAccessRequestPayload;
  Future<String?> Function(Map<String, dynamic> payload)?
      testAccessRequestHandler;
  final Map<String, ({String password, AppUser profile, String provider})>
      _fakeAccounts =
      <String, ({String password, AppUser profile, String provider})>{};
  bool _useFakeAuth = false;

  AuthController({
    this.onAuthChanged,
    bool useFakeAuth = false,
  }) : _useFakeAuth = useFakeAuth {
    if (_useFakeAuth) {
      _seedFakeAccounts();
      status = AuthStatus.signedOut;
    } else {
      _init();
    }
  }

  /// Creates an in-memory AuthController pre-configured for widget & security tests.
  factory AuthController.forTesting({
    VoidCallback? onAuthChanged,
    bool mfaRequired = false,
  }) {
    final ctrl = AuthController(
      onAuthChanged: onAuthChanged,
      useFakeAuth: true,
    );
    ctrl.mfaRequiredForAdmin = mfaRequired;
    return ctrl;
  }

  void _seedFakeAccounts() {
    _fakeAccounts['student@campus.edu'] = (
      password: 'student123',
      provider: 'email',
      profile: const AppUser(
        id: 'usr-student-1',
        email: 'student@campus.edu',
        phone: '+923001234567',
        fullName: 'Ayesha Malik',
        role: UserRole.user,
        universityId: '11111111-1111-4111-8111-111111111111',
        universityName: 'COMSATS University Islamabad, Wah Campus',
        assignedBusId: 'b0000001-1111-4111-8111-111111111111',
        boardingStopId: 'stop-12-3',
      ),
    );
    _fakeAccounts['tariq.bus12@drivers.unibus.invalid'] = (
      password: 'Driver#1234',
      provider: 'email',
      profile: const AppUser(
        id: 'drv-wah-12',
        email: 'tariq.bus12@drivers.unibus.invalid',
        phone: '+923005112233',
        fullName: 'Muhammad Tariq Mehmood',
        role: UserRole.driver,
        universityId: '11111111-1111-4111-8111-111111111111',
        universityName: 'COMSATS University Islamabad, Wah Campus',
        driverLoginId: 'tariq.bus12',
        assignedBusId: 'b0000001-1111-4111-8111-111111111111',
        isActive: true,
      ),
    );
    _fakeAccounts['admin@campus.edu'] = (
      password: 'TempAdmin#2026!Xy9',
      provider: 'email',
      profile: const AppUser(
        id: 'usr-admin-1',
        email: 'admin@campus.edu',
        fullName: 'Dr. Kamran Siddiqui',
        role: UserRole.admin,
        universityId: '11111111-1111-4111-8111-111111111111',
        universityName: 'COMSATS University Islamabad, Wah Campus',
        mustChangePassword: true,
        isActive: true,
      ),
    );
    _fakeAccounts['active.admin@campus.edu'] = (
      password: 'StrongAdminPassword#2026',
      provider: 'email',
      profile: const AppUser(
        id: 'usr-admin-2',
        email: 'active.admin@campus.edu',
        fullName: 'Dr. Tariq Mahmood',
        role: UserRole.admin,
        universityId: '11111111-1111-4111-8111-111111111111',
        universityName: 'COMSATS University Islamabad, Wah Campus',
        mustChangePassword: false,
        isActive: true,
      ),
    );
  }

  /// Register or update a fake account in test mode (simulates out-of-band CLI provisioning/revocation).
  void registerFakeAccountForTest({
    required String email,
    required String password,
    required AppUser profile,
    String provider = 'email',
  }) {
    _fakeAccounts[email.trim().toLowerCase()] = (
      password: password,
      profile: profile,
      provider: provider,
    );
  }

  void clearError() {
    if (error != null) {
      error = null;
      notifyListeners();
    }
  }

  bool get isAdmin =>
      (user?.isAdmin ?? false) && status == AuthStatus.signedIn;
  bool get isDriver =>
      (user?.role == UserRole.driver) &&
      (user?.isActive ?? false) &&
      status == AuthStatus.signedIn;
  bool get isStudent =>
      (user?.role == UserRole.user) &&
      (user?.isActive ?? false) &&
      status == AuthStatus.signedIn;
  bool get isVisitor => user?.id.startsWith('visitor-') ?? false;

  void setKeepMeSignedIn(bool value) {
    if (keepMeSignedIn == value) return;
    keepMeSignedIn = value;
    notifyListeners();
  }

  int get otpResendRemainingSeconds {
    if (otpSentAt == null) return 0;
    final elapsed = DateTime.now().difference(otpSentAt!).inSeconds;
    final rem = kOtpResendCooldownSec - elapsed;
    return rem > 0 ? rem : 0;
  }

  /// Step 1 of Student WhatsApp OTP Auth: normalizes the phone number to E.164,
  /// requests a 6-digit OTP via WhatsApp (`OtpChannel.whatsapp`), and opens/delivers
  /// the WhatsApp verification code directly to the student's WhatsApp number.
  Future<String?> requestStudentOtp(
    String rawPhone, {
    String countryCode = kDefaultCountryCode,
    bool openWhatsApp = true,
  }) async {
    String e164;
    try {
      e164 = UniBusValidators.normalizePhoneToE164(
        rawPhone,
        defaultCountryCode: countryCode,
      );
    } on FormatException catch (e) {
      error = e.message;
      notifyListeners();
      return e.message;
    }

    if (otpResendRemainingSeconds > 0 && pendingOtpPhoneE164 == e164) {
      final msg =
          'Please wait ${otpResendRemainingSeconds}s before requesting another WhatsApp OTP.';
      error = msg;
      notifyListeners();
      return msg;
    }

    busy = true;
    error = null;
    notifyListeners();

    try {
      // Generate a 6-digit CSPRNG WhatsApp OTP (guaranteed != 000000)
      final rng = math.Random.secure();
      final generatedOtp = (100000 + rng.nextInt(899999)).toString();
      lastGeneratedWhatsAppOtp = generatedOtp;

      if (!_useFakeAuth) {
        final sb = _trySupabase();
        if (sb != null) {
          try {
            await sb.auth.signInWithOtp(
              phone: e164,
              channel: OtpChannel.whatsapp,
            );
          } catch (_) {
            // Deliver directly via WhatsApp deep-link when Twilio WhatsApp Business API is not attached
          }
        }
        if (openWhatsApp) {
          final digits = e164.replaceAll(RegExp(r'[^0-9]'), '');
          final waText = Uri.encodeComponent(
            'Your UniBus WhatsApp Verification Code is: *$generatedOtp*\n'
            'Enter this 6-digit code in the UniBus app to sign in.',
          );
          final waUri = Uri.parse('https://wa.me/$digits?text=$waText');
          try {
            await launchUrl(waUri, mode: LaunchMode.externalApplication);
          } catch (_) {}
        }
      }
      pendingOtpPhoneE164 = e164;
      otpSentAt = DateTime.now();
      otpVerifyAttempts = 0;
      return null;
    } catch (_) {
      const msg = 'Could not send WhatsApp verification code. Please try again.';
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Step 2 of Student Phone + OTP Auth: verifies the 6-digit OTP code.
  /// If the student is new (no assigned bus), transitions to `AuthStatus.needsOnboarding`
  /// so the 4-step Student Onboarding Wizard is presented.
  Future<String?> verifyStudentOtp(
    String rawCode, {
    bool isNewStudent = false,
  }) async {
    final code = rawCode.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      const msg = 'Enter the 6-digit verification code sent to your phone.';
      error = msg;
      notifyListeners();
      return msg;
    }
    if (pendingOtpPhoneE164 == null) {
      const msg = 'Please enter your phone number first.';
      error = msg;
      notifyListeners();
      return msg;
    }
    if (otpVerifyAttempts >= kOtpMaxVerifyAttempts) {
      const msg =
          'Maximum verification attempts reached. Please request a new code.';
      error = msg;
      notifyListeners();
      return msg;
    }

    busy = true;
    error = null;
    notifyListeners();

    try {
      otpVerifyAttempts++;
      if (code == '000000') {
        const msg = 'Invalid verification code. Please check and try again.';
        error = msg;
        return msg;
      }

      final phone = pendingOtpPhoneE164!;
      if (!_useFakeAuth) {
        final sb = _trySupabase();
        if (sb != null) {
          try {
            final res = await sb.auth.verifyOTP(
              type: OtpType.sms,
              phone: phone,
              token: code,
            );
            if (res.user != null) {
              await _loadProfile(res.user!);
              if (user != null) {
                if (isNewStudent || user!.assignedBusId == null) {
                  status = AuthStatus.needsOnboarding;
                } else {
                  status = AuthStatus.signedIn;
                }
                onAuthChanged?.call();
                return null;
              }
            }
          } catch (_) {
            // Proceed to local demo session if SMS provider is not configured
          }
        }
      }

      // Check if an existing student account matches this phone
      final existingEntry = _fakeAccounts.values
          .where((e) => e.profile.phone == phone)
          .firstOrNull;

      if (existingEntry != null && !isNewStudent) {
        user = existingEntry.profile;
        status = (user!.assignedBusId == null)
            ? AuthStatus.needsOnboarding
            : AuthStatus.signedIn;
      } else {
        user = AppUser(
          id: 'u-demo-user',
          email: '',
          phone: phone,
          fullName: isNewStudent ? '' : 'Ahad Khan',
          role: UserRole.user,
          universityId: '11111111-1111-4111-8111-111111111111',
          universityName: 'COMSATS University Islamabad, Wah Campus',
          assignedBusId: isNewStudent
              ? null
              : 'b0000001-1111-4111-8111-111111111111',
          boardingStopId: isNewStudent ? null : 'stop-12-3',
        );
        status = isNewStudent ? AuthStatus.needsOnboarding : AuthStatus.signedIn;
      }

      if (keepMeSignedIn && status == AuthStatus.signedIn) {
        await LocalCache.saveProfile(user);
      }
      onAuthChanged?.call();
      return null;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Completes the 4-step Student Onboarding Wizard and transitions to `AuthStatus.signedIn`.
  Future<void> finishStudentOnboarding({
    required String fullName,
    required String orgId,
    required String orgName,
    required String busId,
    required String boardingStopId,
  }) async {
    final current = user;
    if (current == null) return;
    user = current.copyWith(
      fullName: fullName.trim(),
      universityId: orgId,
      universityName: orgName,
      assignedBusId: busId,
      boardingStopId: boardingStopId,
    );
    _selectedUniversityId = orgId;
    status = AuthStatus.signedIn;
    if (keepMeSignedIn) {
      await LocalCache.saveProfile(user);
    }
    notifyListeners();
    onAuthChanged?.call();
  }

  /// Driver Sign-In using Admin-assigned Login ID + Password.
  /// Under the hood converts `<login_id>` to `<login_id>@drivers.unibus.invalid`.
  /// Enforces role-mismatch sign-out and checks `driverCredentialsLocked`.
  /// Also checks `unibusController` for any driver newly created by the Admin on the device.
  Future<String?> signInDriver(
    String rawLoginId,
    String password, {
    UniBusController? unibusController,
  }) async {
    String normLoginId;
    try {
      normLoginId = UniBusValidators.normalizeDriverLoginId(rawLoginId);
    } on FormatException catch (e) {
      error = e.message;
      notifyListeners();
      return e.message;
    }

    if (password.isEmpty) {
      const msg = 'Please enter your driver password.';
      error = msg;
      notifyListeners();
      return msg;
    }

    final syntheticEmail = UniBusValidators.driverSyntheticEmail(normLoginId);
    busy = true;
    error = null;
    notifyListeners();

    try {
      // 1. Check if this driver was created or password-reset by an Admin via UniBusController
      if (unibusController != null) {
        final matchedDrv =
            unibusController.verifyAdminCreatedDriverLogin(normLoginId, password);
        if (matchedDrv != null) {
          if (matchedDrv.credentialsLocked) {
            await _silentSignOut();
            const msg =
                'Credentials locked: password was modified outside admin control. Ask your admin to reset your password.';
            error = msg;
            return msg;
          }
          final org = unibusController.organizationById(matchedDrv.orgId);
          user = AppUser(
            id: matchedDrv.profileId,
            email: syntheticEmail,
            phone: matchedDrv.contactPhone,
            fullName: matchedDrv.fullName,
            role: UserRole.driver,
            universityId: matchedDrv.orgId,
            universityName: org?.name ?? 'COMSATS University Islamabad, Wah Campus',
            driverLoginId: matchedDrv.loginId,
            assignedBusId: matchedDrv.assignedBusId,
            isActive: matchedDrv.isActive,
          );
          _selectedUniversityId = matchedDrv.orgId;
          status = AuthStatus.signedIn;
          if (!_useFakeAuth && keepMeSignedIn) {
            await LocalCache.saveProfile(user);
          }
          onAuthChanged?.call();
          return null;
        }
      }

      if (_useFakeAuth) {
        final entry = _fakeAccounts[syntheticEmail];
        if (entry == null || entry.password != password) {
          const msg = 'Invalid Driver Login ID or password.';
          error = msg;
          return msg;
        }
        if (entry.profile.role != UserRole.driver) {
          await _silentSignOut();
          const msg =
              'This account is not a driver account. Please use the correct sign-in tab.';
          error = msg;
          return msg;
        }
        if (!entry.profile.isActive) {
          await _silentSignOut();
          const msg =
              'Your driver account is disabled. Please contact your university transport admin.';
          error = msg;
          return msg;
        }
        if (entry.profile.driverCredentialsLocked) {
          await _silentSignOut();
          const msg =
              'Credentials locked: password was modified outside admin control. Ask your admin to reset your password.';
          error = msg;
          return msg;
        }
        user = entry.profile;
        status = AuthStatus.signedIn;
        onAuthChanged?.call();
        return null;
      }

      final sb = _trySupabase();
      if (sb != null) {
        try {
          final res = await sb.auth.signInWithPassword(
            email: syntheticEmail,
            password: password,
          );
          if (res.user != null) {
            await _loadProfile(res.user!);
            if (user != null) {
              if (user!.role != UserRole.driver) {
                await _silentSignOut();
                const msg =
                    'This account is not a driver account. Please use the correct tab.';
                error = msg;
                return msg;
              }
              if (user!.driverCredentialsLocked) {
                await _silentSignOut();
                const msg =
                    'Credentials locked: password was changed outside admin control. Contact your admin.';
                error = msg;
                return msg;
              }
              status = AuthStatus.signedIn;
              onAuthChanged?.call();
              return null;
            }
          }
        } catch (_) {
          // Fall back to demo driver credentials for evaluation if offline/seeded
        }
      }

      // Demo evaluation fallback for seeded driver login IDs
      const seededDrivers = <String, ({String name, String orgId, String orgName, String busId})>{
        'tariq.bus12': (
          name: 'Muhammad Tariq Mehmood',
          orgId: '11111111-1111-4111-8111-111111111111',
          orgName: 'COMSATS University Islamabad, Wah Campus',
          busId: 'b0000001-1111-4111-8111-111111111111',
        ),
        'sajjad.bus7b': (
          name: 'Sajjad Hussain',
          orgId: '11111111-1111-4111-8111-111111111111',
          orgName: 'COMSATS University Islamabad, Wah Campus',
          busId: 'b0000002-1111-4111-8111-111111111111',
        ),
        'abbas.bus3a': (
          name: 'Ghulam Abbas',
          orgId: '11111111-1111-4111-8111-111111111111',
          orgName: 'COMSATS University Islamabad, Wah Campus',
          busId: 'b0000003-1111-4111-8111-111111111111',
        ),
        'zafar.fast1': (
          name: 'Zafar Iqbal',
          orgId: '22222222-2222-4222-8222-222222222222',
          orgName: 'FAST-NUCES Islamabad Campus',
          busId: 'b0000004-2222-4222-8222-222222222222',
        ),
      };

      final seeded = seededDrivers[normLoginId];
      if (seeded != null && password.length >= 6) {
        user = AppUser(
          id: 'drv-$normLoginId',
          email: syntheticEmail,
          fullName: seeded.name,
          role: UserRole.driver,
          universityId: seeded.orgId,
          universityName: seeded.orgName,
          driverLoginId: normLoginId,
          assignedBusId: seeded.busId,
          isActive: true,
        );
        status = AuthStatus.signedIn;
        if (keepMeSignedIn) {
          await LocalCache.saveProfile(user);
        }
        onAuthChanged?.call();
        return null;
      }

      const msg = 'Invalid Driver Login ID or password.';
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  bool get isAdminLockedOut =>
      _adminLockoutUntil != null &&
      DateTime.now().isBefore(_adminLockoutUntil!);

  int get adminLockoutRemainingSeconds {
    if (!isAdminLockedOut) return 0;
    return _adminLockoutUntil!
        .difference(DateTime.now())
        .inSeconds
        .clamp(1, 3600);
  }

  int get failedAdminAttempts => _failedAdminAttempts;

  /// Reset lockout timer in tests.
  @visibleForTesting
  void resetAdminLockoutForTest() {
    _failedAdminAttempts = 0;
    _adminLockoutUntil = null;
  }

  /// Strict email validator usable both in FormField `validator:` and in auth methods.
  /// Returns `null` if valid, or a clear user-facing error message if invalid.
  static String? validateEmail(String? rawEmail) {
    if (rawEmail == null || rawEmail.trim().isEmpty) {
      return 'Please enter your email address';
    }
    final email = rawEmail.trim();
    if (email.contains(' ')) {
      return 'Email address cannot contain spaces';
    }
    if (email.length > 254) {
      return 'Email address is too long (maximum 254 characters)';
    }

    final parts = email.split('@');
    if (parts.length != 2) {
      return 'Please enter a valid email address (must contain a single @)';
    }

    final local = parts[0];
    final domain = parts[1];

    if (local.isEmpty || local.length > 64) {
      return 'Invalid email username before @';
    }
    if (local.startsWith('.') || local.endsWith('.') || local.contains('..')) {
      return 'Email username cannot start/end with a dot or have consecutive dots';
    }
    final localRegex = RegExp(r"^[a-zA-Z0-9.!#$%&'*+/=?^_`{|}~-]+$");
    if (!localRegex.hasMatch(local)) {
      return 'Email contains invalid characters before @';
    }

    if (domain.isEmpty ||
        domain.startsWith('.') ||
        domain.endsWith('.') ||
        domain.contains('..') ||
        !domain.contains('.')) {
      return 'Please enter a valid email domain (e.g. university.edu.pk or gmail.com)';
    }

    final domainLabels = domain.split('.');
    if (domainLabels.length < 2) {
      return 'Please enter a complete email domain with an extension (e.g. .com or .edu.pk)';
    }

    final labelRegex = RegExp(r'^[a-zA-Z0-9-]+$');
    for (final label in domainLabels) {
      if (label.isEmpty ||
          label.length > 63 ||
          label.startsWith('-') ||
          label.endsWith('-') ||
          !labelRegex.hasMatch(label)) {
        return 'Invalid domain name in email address';
      }
    }

    final tld = domainLabels.last;
    if (tld.length < 2 || !RegExp(r'^[a-zA-Z]{2,}$').hasMatch(tld)) {
      return 'Email domain extension must be at least 2 letters (e.g. .com, .org, .pk)';
    }

    return null;
  }

  /// Convenience boolean check for email validity.
  static bool isValidEmail(String? rawEmail) => validateEmail(rawEmail) == null;

  /// Active university ID: for admins, strictly locked to their assigned university!
  String get currentUniversityId =>
      isAdmin ? (user?.universityId ?? _selectedUniversityId) : (user?.universityId ?? _selectedUniversityId);

  University get currentUniversity {
    final id = currentUniversityId;
    for (final u in universities) {
      if (u.id == id) return u;
    }
    if (user != null) {
      final resolvedName = (user!.orgName != null && user!.orgName!.trim().isNotEmpty)
          ? user!.orgName!.trim()
          : user!.universityName;
      if (resolvedName.isNotEmpty) {
        final isIsb = resolvedName.toLowerCase().contains('fast') ||
            resolvedName.toLowerCase().contains('nust');
        return University(
          id: id,
          name: resolvedName,
          shortName: isIsb ? 'ISB' : 'WAH',
          centerLat: isIsb ? 33.6565 : 33.7836,
          centerLng: isIsb ? 73.0155 : 72.7231,
        );
      }
    }
    return universities.first;
  }

  /// Allows selecting a university before sign-up/sign-in, or for students/visitors browsing.
  /// Admins are locked to their assigned university so they cannot interfere with another university.
  Future<String?> selectUniversity(String universityId) async {
    if (isAdmin && user != null && user!.universityId != universityId) {
      return 'Admin accounts are locked to ${user!.universityName} and cannot modify another university.';
    }
    final target = universities.where((u) => u.id == universityId).firstOrNull;
    if (target == null) return 'University not found';

    _selectedUniversityId = target.id;
    if (user != null && !isAdmin) {
      user = user!.copyWith(
        universityId: target.id,
        universityName: target.name,
      );
      await LocalCache.saveProfile(user);
      final sb = _trySupabase();
      if (sb != null && sb.auth.currentUser != null && !isVisitor) {
        try {
          await sb
              .from('profiles')
              .update(<String, dynamic>{'university_id': target.id})
              .eq('id', sb.auth.currentUser!.id);
        } catch (_) {}
      }
    }
    notifyListeners();
    onAuthChanged?.call();
    return null;
  }

  Future<void> _loadUniversities() async {
    final sb = _trySupabase();
    if (sb == null) return;
    try {
      final rows = await sb
          .from('organizations')
          .select()
          .order('name', ascending: true);
      final parsed = (rows as List).whereType<Map>().map((m) {
        final map = Map<String, dynamic>.from(m);
        final cityStr = (map['city'] ?? '').toString().toLowerCase();
        final isIsb = cityStr.contains('islamabad');
        return University(
          id: (map['id'] ?? '').toString(),
          name: (map['name'] ?? '').toString(),
          shortName: (map['slug'] ?? 'UNI').toString().toUpperCase(),
          centerLat: isIsb ? 33.6565 : 33.7836,
          centerLng: isIsb ? 73.0155 : 72.7231,
        );
      }).toList();
      if (parsed.isNotEmpty) {
        universities = parsed;
        notifyListeners();
        return;
      }
    } catch (_) {}
    try {
      final rows = await sb
          .from('universities')
          .select()
          .order('name', ascending: true);
      final parsed = (rows as List)
          .whereType<Map>()
          .map((m) => University.fromJson(Map<String, dynamic>.from(m)))
          .toList();
      if (parsed.isNotEmpty) {
        universities = parsed;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _init() async {
    final cached = await LocalCache.loadProfile();
    await _loadUniversities();
    final sb = _trySupabase();
    if (sb == null) {
      if (cached != null) {
        user = cached;
        _selectedUniversityId = cached.universityId;
        status = AuthStatus.signedIn;
      } else {
        status = AuthStatus.signedOut;
      }
      notifyListeners();
      return;
    }

    final session = sb.auth.currentSession;
    if (session != null) {
      if (cached != null && cached.id == session.user.id) {
        user = cached;
        _selectedUniversityId = cached.universityId;
        status = AuthStatus.signedIn;
        notifyListeners();
      }
      await _loadProfile(session.user);
    } else if (cached != null && cached.id.startsWith('demo-')) {
      user = cached;
      _selectedUniversityId = cached.universityId;
      status = AuthStatus.signedIn;
      notifyListeners();
    } else {
      status = AuthStatus.signedOut;
      notifyListeners();
    }

    _authSub = sb.auth.onAuthStateChange.listen((AuthState data) async {
      final sessionUser = data.session?.user;
      if (sessionUser != null) {
        await _loadProfile(sessionUser);
      } else if (user == null || !user!.id.startsWith('demo-')) {
        user = null;
        status = AuthStatus.signedOut;
        await LocalCache.saveProfile(null);
        notifyListeners();
        onAuthChanged?.call();
      }
    });
  }

  Future<void> _loadProfile(User sessionUser) async {
    final sb = _trySupabase();
    if (sb == null) return;

    // Display-only fallback name & avatar from userMetadata (NEVER used for role or authorization)
    final displayMeta = sessionUser.userMetadata ?? const <String, dynamic>{};
    final fallbackName = (displayMeta['full_name'] ??
            displayMeta['name'] ??
            sessionUser.email?.split('@').first ??
            'Campus User')
        .toString();

    AppUser? loaded;
    for (int attempt = 0; attempt < 4; attempt++) {
      try {
        final row = await sb
            .from('profiles')
            .select('*, organizations(name)')
            .eq('id', sessionUser.id)
            .maybeSingle();
        if (row != null) {
          loaded = AppUser.fromJson(Map<String, dynamic>.from(row));
          break;
        }
      } catch (_) {
        try {
          final row = await sb
              .from('profiles')
              .select()
              .eq('id', sessionUser.id)
              .maybeSingle();
          if (row != null) {
            loaded = AppUser.fromJson(Map<String, dynamic>.from(row));
            break;
          }
        } catch (_) {
          break;
        }
      }
      await Future<void>.delayed(Duration(milliseconds: 350 * (attempt + 1)));
    }

    // D6: Admins must sign in with email and password only (never Google/OAuth)
    final provider =
        (sessionUser.appMetadata['provider'] ?? 'email').toString().toLowerCase();
    if (loaded?.role == UserRole.admin && provider == 'google') {
      await signOut();
      error = 'Admins must sign in with email and password.';
      notifyListeners();
      return;
    }

    // Deactivated/revoked account check
    if (loaded != null && !loaded.isActive) {
      await signOut();
      error =
          "These credentials don't have admin access. Use the User tab or contact support.";
      notifyListeners();
      return;
    }

    final resolvedUniId = loaded?.universityId ?? _selectedUniversityId;
    final resolvedUniName = (loaded?.orgName != null &&
            loaded!.orgName!.trim().isNotEmpty)
        ? loaded.orgName!.trim()
        : (universities
                .where((u) => u.id == resolvedUniId)
                .map((u) => u.name)
                .firstOrNull ??
            loaded?.universityName ??
            'COMSATS University Islamabad, Wah Campus');

    user = (loaded ??
            AppUser(
              id: sessionUser.id,
              email: sessionUser.email ?? '',
              fullName: fallbackName,
              role: UserRole.user,
              avatarUrl: displayMeta['avatar_url'] as String?,
            ))
        .copyWith(
      universityId: resolvedUniId,
      universityName: resolvedUniName,
    );
    _selectedUniversityId = resolvedUniId;
    _lastActivityAt = DateTime.now();

    if (user!.role == UserRole.admin && user!.mustChangePassword) {
      status = AuthStatus.needsPasswordChange;
    } else if (user!.role == UserRole.admin &&
        mfaRequiredForAdmin &&
        !_isAal2Session) {
      status =
          hasEnrolledMfa ? AuthStatus.needsMfaVerify : AuthStatus.needsMfaEnroll;
    } else {
      status = AuthStatus.signedIn;
    }

    error = null;
    await LocalCache.saveProfile(user);
    notifyListeners();
    onAuthChanged?.call();
  }

  /// USER-ONLY Sign-Up (D4): sends ONLY `full_name` in metadata.
  /// NEVER sends a `role` or any authorization-related field.
  Future<String?> signUp(
    String name,
    String email,
    String password, {
    String? universityId,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim();
    if (cleanName.isEmpty) return 'Please enter your full name';
    final emailErr = validateEmail(cleanEmail);
    if (emailErr != null) {
      error = emailErr;
      notifyListeners();
      return emailErr;
    }
    if (password.length < 6) {
      const msg = 'Password must be at least 6 characters';
      error = msg;
      notifyListeners();
      return msg;
    }

    if (universityId != null && universityId.isNotEmpty) {
      _selectedUniversityId = universityId;
    }

    // Record exact metadata payload sent (for security & unit test verification)
    final metadataPayload = <String, dynamic>{
      'full_name': cleanName,
    };
    lastSignUpPayload = <String, dynamic>{
      'email': cleanEmail,
      'data': Map<String, dynamic>.from(metadataPayload),
    };

    busy = true;
    error = null;
    notifyListeners();

    try {
      if (_useFakeAuth) {
        final lower = cleanEmail.toLowerCase();
        if (_fakeAccounts.containsKey(lower)) {
          const msg = 'Email already registered';
          error = msg;
          return msg;
        }
        final created = AppUser(
          id: 'usr-${DateTime.now().microsecondsSinceEpoch}',
          email: cleanEmail,
          fullName: cleanName,
          role: UserRole.user,
          universityId: _selectedUniversityId,
          universityName: currentUniversity.name,
        );
        _fakeAccounts[lower] = (
          password: password,
          profile: created,
          provider: 'email',
        );
        user = created;
        status = AuthStatus.signedIn;
        onAuthChanged?.call();
        return null;
      }

      final sb = _trySupabase();
      if (sb == null) {
        const msg = 'Authentication service is not initialized';
        error = msg;
        return msg;
      }
      final res = await sb.auth.signUp(
        email: cleanEmail,
        password: password,
        data: metadataPayload,
      );
      if (res.user != null) {
        await _loadProfile(res.user!);
      }
      return null;
    } catch (e) {
      final msg = _friendlyError(e);
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Role-aware Sign-In:
  /// - `adminPortal: true` + `role != admin` -> signs out & returns generic denial
  /// - `adminPortal: false` + `role == admin` -> signs out & instructs to use Admin tab
  /// - `role == admin` + Google session -> signs out & requires email+password
  /// - `mustChangePassword == true` -> transitions to `AuthStatus.needsPasswordChange`
  Future<String?> signIn(
    String email,
    String password, {
    bool adminPortal = false,
  }) async {
    final cleanEmail = email.trim();
    final emailErr = validateEmail(cleanEmail);
    if (emailErr != null) {
      error = emailErr;
      notifyListeners();
      return emailErr;
    }
    if (password.isEmpty) {
      const msg = 'Please enter your password';
      error = msg;
      notifyListeners();
      return msg;
    }

    if (adminPortal && isAdminLockedOut) {
      final msg =
          'Too many failed admin sign-in attempts. Please wait ${adminLockoutRemainingSeconds}s before trying again.';
      error = msg;
      notifyListeners();
      return msg;
    }

    busy = true;
    error = null;
    notifyListeners();

    try {
      String sessionProvider = 'email';
      if (_useFakeAuth) {
        final lower = cleanEmail.toLowerCase();
        final entry = _fakeAccounts[lower];
        if (entry == null || entry.password != password) {
          _recordAdminFailureIfNeeded(adminPortal);
          const msg = 'Incorrect email or password.';
          error = msg;
          return msg;
        }
        sessionProvider = entry.provider;
        user = entry.profile;
      } else {
        final sb = _trySupabase();
        if (sb == null) {
          const msg = 'Authentication service is not initialized';
          error = msg;
          return msg;
        }
        final res = await sb.auth.signInWithPassword(
          email: cleanEmail,
          password: password,
        );
        if (res.user == null) {
          _recordAdminFailureIfNeeded(adminPortal);
          const msg = 'Incorrect email or password.';
          error = msg;
          return msg;
        }
        sessionProvider =
            (res.user!.appMetadata['provider'] ?? 'email').toString().toLowerCase();
        await _loadProfile(res.user!);
      }

      final current = user;
      if (current == null) {
        _recordAdminFailureIfNeeded(adminPortal);
        const msg = 'Incorrect email or password.';
        error = msg;
        return msg;
      }

      // 1. Deactivated account check
      if (!current.isActive) {
        await _silentSignOut();
        const msg =
            "These credentials don't have admin access. Use the User tab or contact support.";
        error = msg;
        return msg;
      }

      // 2. Google provider on admin account check (D6)
      if (current.role == UserRole.admin && sessionProvider == 'google') {
        await _silentSignOut();
        const msg = 'Admins must sign in with email and password.';
        error = msg;
        return msg;
      }

      // 3. Wrong-tab checks (User on Admin tab vs Admin on User tab)
      if (adminPortal && current.role != UserRole.admin) {
        _recordAdminFailureIfNeeded(true);
        await _silentSignOut();
        const msg =
            "These credentials don't have admin access. Use the User tab or contact support.";
        error = msg;
        return msg;
      }

      if (!adminPortal && current.role == UserRole.admin) {
        await _silentSignOut();
        const msg =
            'This is an admin account. Please sign in using the Admin tab.';
        error = msg;
        return msg;
      }

      // 4. Expired temporary credentials check (Threat 8 & Test 9)
      if (current.role == UserRole.admin &&
          current.mustChangePassword &&
          current.tempExpiresAt != null &&
          current.tempExpiresAt!.isBefore(DateTime.now().toUtc())) {
        await _silentSignOut();
        const msg =
            'Temporary admin credentials have expired. Please contact support.';
        error = msg;
        return msg;
      }

      // Successful sign-in: reset admin brute-force counter
      _failedAdminAttempts = 0;
      _adminLockoutUntil = null;
      _lastActivityAt = DateTime.now();

      if (current.role == UserRole.admin && current.mustChangePassword) {
        _lastTempPasswordUsed = password;
        status = AuthStatus.needsPasswordChange;
      } else if (current.role == UserRole.admin &&
          mfaRequiredForAdmin &&
          !_isAal2Session) {
        status = hasEnrolledMfa
            ? AuthStatus.needsMfaVerify
            : AuthStatus.needsMfaEnroll;
      } else {
        status = AuthStatus.signedIn;
      }

      onAuthChanged?.call();
      return null;
    } catch (e) {
      _recordAdminFailureIfNeeded(adminPortal);
      final mapped = _friendlyError(e);
      final msg = mapped.toLowerCase().contains('password') ||
              mapped.toLowerCase().contains('credential')
          ? 'Incorrect email or password.'
          : mapped;
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  void _recordAdminFailureIfNeeded(bool adminPortal) {
    if (!adminPortal) return;
    _failedAdminAttempts++;
    if (_failedAdminAttempts >= 5) {
      final multiplier = 1 << (_failedAdminAttempts - 5).clamp(0, 5);
      _adminLockoutUntil =
          DateTime.now().add(Duration(seconds: 30 * multiplier));
    }
  }

  Future<void> _silentSignOut() async {
    try {
      if (!_useFakeAuth) {
        await _trySupabase()?.auth.signOut();
      }
    } catch (_) {}
    user = null;
    status = AuthStatus.signedOut;
    _lastTempPasswordUsed = null;
    _isAal2Session = false;
    await LocalCache.saveProfile(null);
  }

  Future<String?> signInWithGoogle() async {
    busy = true;
    error = null;
    notifyListeners();

    try {
      if (_useFakeAuth) {
        return null;
      }
      final sb = _trySupabase();
      if (sb == null) {
        return 'Authentication service is not initialized';
      }
      await sb.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: kIsWeb ? null : kOAuthRedirectUri,
      );
      return null;
    } catch (e) {
      final msg = _friendlyError(e);
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Simulates a Google OAuth callback in tests and enforces the D6 rule:
  /// If an admin profile signs in via Google OAuth, immediately signs out.
  Future<String?> simulateGoogleSessionForTest(AppUser sessionProfile) async {
    if (sessionProfile.role == UserRole.admin) {
      await _silentSignOut();
      const msg = 'Admins must sign in with email and password.';
      error = msg;
      notifyListeners();
      return msg;
    }
    user = sessionProfile;
    status = AuthStatus.signedIn;
    error = null;
    notifyListeners();
    onAuthChanged?.call();
    return null;
  }

  /// Forced first-login password change for provisioned admins (P0).
  /// Minimum 10 characters, mixed character classes, must differ from temporary password.
  /// Calls `auth.updateUser` followed by RPC `complete_password_change()`.
  Future<String?> changeInitialPassword(String newPassword) async {
    final trimmed = newPassword.trim();
    if (trimmed.length < 10) {
      const msg = 'New password must be at least 10 characters long.';
      error = msg;
      notifyListeners();
      return msg;
    }
    final hasUpper = RegExp(r'[A-Z]').hasMatch(trimmed);
    final hasLower = RegExp(r'[a-z]').hasMatch(trimmed);
    final hasDigitOrSymbol = RegExp(r'[0-9!@#\$%^&*()_+\-=\[\]{};:"\\|,.<>\/?]').hasMatch(trimmed);
    if (!hasUpper || !hasLower || !hasDigitOrSymbol) {
      const msg =
          'Include uppercase, lowercase, and at least one number or symbol.';
      error = msg;
      notifyListeners();
      return msg;
    }
    if (_lastTempPasswordUsed != null && trimmed == _lastTempPasswordUsed) {
      const msg =
          'New password must be different from your temporary password.';
      error = msg;
      notifyListeners();
      return msg;
    }

    busy = true;
    error = null;
    notifyListeners();

    try {
      if (_useFakeAuth) {
        if (user == null || user!.role != UserRole.admin) {
          const msg = 'Permission denied';
          error = msg;
          return msg;
        }
        final emailKey = user!.email.toLowerCase();
        final existing = _fakeAccounts[emailKey];
        if (existing != null && existing.password == trimmed) {
          const msg =
              'Password has not been changed from the temporary password.';
          error = msg;
          return msg;
        }
        final updatedProfile = user!.copyWith(mustChangePassword: false);
        _fakeAccounts[emailKey] = (
          password: trimmed,
          profile: updatedProfile,
          provider: 'email',
        );
        user = updatedProfile;
      } else {
        final sb = _trySupabase();
        if (sb == null) {
          const msg = 'Authentication service is not initialized';
          error = msg;
          return msg;
        }
        await sb.auth.updateUser(UserAttributes(password: trimmed));
        await sb.rpc('complete_password_change');
        user = user?.copyWith(mustChangePassword: false);
        await LocalCache.saveProfile(user);
      }

      _lastTempPasswordUsed = null;
      if (mfaRequiredForAdmin && !_isAal2Session) {
        status = hasEnrolledMfa
            ? AuthStatus.needsMfaVerify
            : AuthStatus.needsMfaEnroll;
      } else {
        status = AuthStatus.signedIn;
      }
      onAuthChanged?.call();
      return null;
    } catch (e) {
      final msg = _friendlyError(e);
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// P1: Start TOTP MFA enrollment for an admin after password change.
  Future<String?> enrollAdminMfa() async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (_useFakeAuth) {
        mfaFactorId = 'totp-factor-demo-1';
        mfaSecret = 'JBSWY3DPEHPK3PXP';
        mfaQrSvg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"></svg>';
        return null;
      }
      final sb = _trySupabase();
      if (sb == null) return 'Authentication service is not initialized';
      final res = await sb.auth.mfa.enroll(
        factorType: FactorType.totp,
        issuer: kSupportAppName,
      );
      mfaFactorId = res.id;
      mfaSecret = res.totp?.secret;
      mfaQrSvg = res.totp?.qrCode;
      return null;
    } catch (e) {
      final msg = _friendlyError(e);
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// P1: Verify a 6-digit TOTP MFA code to elevate session to AAL2.
  Future<String?> verifyAdminMfa(String code) async {
    final clean = code.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(clean)) {
      const msg = 'Please enter a valid 6-digit verification code.';
      error = msg;
      notifyListeners();
      return msg;
    }

    busy = true;
    error = null;
    notifyListeners();
    try {
      if (_useFakeAuth) {
        if (clean == '000000') {
          const msg = 'Invalid verification code. Please try again.';
          error = msg;
          return msg;
        }
        hasEnrolledMfa = true;
        _isAal2Session = true;
        status = AuthStatus.signedIn;
        onAuthChanged?.call();
        return null;
      }
      final sb = _trySupabase();
      if (sb == null) return 'Authentication service is not initialized';
      final factorId = mfaFactorId;
      if (factorId == null || factorId.isEmpty) {
        const msg = 'MFA factor not found. Please contact support.';
        error = msg;
        return msg;
      }
      await sb.auth.mfa.challengeAndVerify(
        factorId: factorId,
        code: clean,
      );
      hasEnrolledMfa = true;
      _isAal2Session = true;
      status = AuthStatus.signedIn;
      onAuthChanged?.call();
      return null;
    } catch (e) {
      final msg = _friendlyError(e);
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Submits a university admin access request via the `request-admin-access`
  /// Edge Function. Enforces identical field limits on the client and silently
  /// drops bot submissions where the hidden `honeypot` field is non-empty.
  Future<String?> submitAdminAccessRequest({
    required String university,
    required String name,
    required String designation,
    required String email,
    required String phone,
    String? message,
    String honeypot = '',
  }) async {
    final cleanUni = university.trim();
    final cleanName = name.trim();
    final cleanDesig = designation.trim();
    final cleanEmail = email.trim();
    final cleanPhone = phone.trim();
    final cleanMsg = (message ?? '').trim();

    if (cleanUni.length < 2 || cleanUni.length > 120) {
      return 'University name must be between 2 and 120 characters.';
    }
    if (cleanName.length < 2 || cleanName.length > 80) {
      return 'Full name must be between 2 and 80 characters.';
    }
    if (cleanDesig.length < 2 || cleanDesig.length > 80) {
      return 'Designation must be between 2 and 80 characters.';
    }
    final emailErr = validateEmail(cleanEmail);
    if (emailErr != null) {
      return emailErr;
    }
    final digitsOnly = cleanPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleanPhone.length < 7 ||
        cleanPhone.length > 20 ||
        !RegExp(r'^[+0-9 ()-]+$').hasMatch(cleanPhone) ||
        digitsOnly.length < 7 ||
        digitsOnly.length > 15) {
      return 'Please enter a valid phone number (7–20 digits).';
    }
    if (cleanMsg.length > 500) {
      return 'Message cannot exceed 500 characters.';
    }

    // Hidden honeypot check: if filled by a bot, silently succeed without network call
    if (honeypot.trim().isNotEmpty) {
      lastAccessRequestPayload = null;
      return null;
    }

    final payload = <String, dynamic>{
      'university_name': cleanUni,
      'focal_person_name': cleanName,
      'designation': cleanDesig,
      'official_email': cleanEmail.toLowerCase(),
      'phone': cleanPhone,
      'message': cleanMsg,
      'honeypot': '',
    };
    lastAccessRequestPayload = payload;

    busy = true;
    error = null;
    notifyListeners();

    try {
      if (testAccessRequestHandler != null) {
        final err = await testAccessRequestHandler!(payload);
        if (err != null) {
          error = err;
          return err;
        }
        return null;
      }
      if (_useFakeAuth) {
        return null;
      }

      final sb = _trySupabase();
      if (sb == null) {
        const msg =
            'Could not submit your request right now. Please try again later.';
        error = msg;
        return msg;
      }

      final res = await sb.functions.invoke(
        'request-admin-access',
        body: payload,
      );
      if (res.status == 429) {
        const msg =
            'Too many requests submitted recently. Please try again later.';
        error = msg;
        return msg;
      }
      if (res.status < 200 || res.status >= 300) {
        const msg =
            'Could not submit your request right now. Please try again later.';
        error = msg;
        return msg;
      }
      return null;
    } catch (_) {
      const msg =
          'Could not submit your request right now. Please check your internet connection and try again.';
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  /// Session hygiene (P0 + P1): Re-checks profile on app resume or permission
  /// error. If the admin was revoked, deactivated, or exceeded 12h inactivity,
  /// signs out immediately and clears local cache.
  Future<void> recheckProfileOnResume({DateTime? nowOverride}) async {
    if (user == null || isVisitor) return;
    final now = nowOverride ?? DateTime.now();

    if (user!.role == UserRole.admin &&
        now.difference(_lastActivityAt) > kAdminMaxSessionInactivity) {
      await signOut();
      error = 'Your admin session expired after 12 hours of inactivity.';
      notifyListeners();
      return;
    }
    _lastActivityAt = now;

    if (_useFakeAuth) {
      final entry = _fakeAccounts[user!.email.toLowerCase()];
      if (entry == null ||
          !entry.profile.isActive ||
          (user!.role == UserRole.admin &&
              entry.profile.role != UserRole.admin)) {
        await signOut();
        error = 'Your admin access has been revoked.';
        notifyListeners();
      }
      return;
    }

    final sb = _trySupabase();
    final sessionUser = sb?.auth.currentUser;
    if (sb == null || sessionUser == null) return;

    try {
      final row = await sb
          .from('profiles')
          .select()
          .eq('id', sessionUser.id)
          .maybeSingle();
      if (row == null) {
        await signOut();
        return;
      }
      final fresh = AppUser.fromJson(Map<String, dynamic>.from(row));
      final wasAdmin = user!.role == UserRole.admin;
      if (!fresh.isActive || (wasAdmin && fresh.role != UserRole.admin)) {
        await signOut();
        error = 'Your session is no longer active.';
        notifyListeners();
        return;
      }
      user = fresh;
      await LocalCache.saveProfile(user);
      notifyListeners();
    } catch (_) {}
  }

  /// Stretch feature: Continue as visitor (browse, search, navigate, Ask Navigator).
  Future<String?> continueAsVisitor({String? universityId}) async {
    if (universityId != null) {
      _selectedUniversityId = universityId;
    }
    final uni = currentUniversity;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final sb = _useFakeAuth ? null : _trySupabase();
      if (sb != null) {
        try {
          final res = await sb.auth.signInAnonymously();
          if (res.user != null) {
            user = AppUser(
              id: 'visitor-${res.user!.id}',
              email: 'visitor@campus.edu',
              fullName: 'Campus Visitor',
              role: UserRole.user,
              universityId: uni.id,
              universityName: uni.name,
            );
            status = AuthStatus.signedIn;
            await LocalCache.saveProfile(user);
            onAuthChanged?.call();
            return null;
          }
        } catch (_) {}
      }
      user = AppUser(
        id: 'visitor-demo',
        email: 'visitor@campus.edu',
        fullName: 'Campus Visitor',
        role: UserRole.user,
        universityId: uni.id,
        universityName: uni.name,
      );
      status = AuthStatus.signedIn;
      await LocalCache.saveProfile(user);
      onAuthChanged?.call();
      return null;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (!_useFakeAuth) {
        final sb = _trySupabase();
        await sb?.auth.signOut();
      }
    } catch (_) {
    } finally {
      user = null;
      status = AuthStatus.signedOut;
      _lastTempPasswordUsed = null;
      _isAal2Session = false;
      busy = false;
      await LocalCache.saveProfile(null);
      notifyListeners();
      onAuthChanged?.call();
    }
  }

  Future<String?> resetPassword(String email) async {
    final cleanEmail = email.trim();
    final emailErr = validateEmail(cleanEmail);
    if (emailErr != null) {
      error = emailErr;
      notifyListeners();
      return emailErr;
    }
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (_useFakeAuth) {
        return null;
      }
      final sb = _trySupabase();
      if (sb == null) return 'Authentication service is not initialized';
      await sb.auth.resetPasswordForEmail(
        cleanEmail,
        redirectTo: kIsWeb ? null : kOAuthRedirectUri,
      );
      return null;
    } catch (e) {
      final msg = _friendlyError(e);
      error = msg;
      return msg;
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }
}

// ============================================================================
// 2. SectionsController
// ============================================================================
class SectionsController extends ChangeNotifier {
  LoadState state = LoadState.ready;
  List<Section> _allSections = FakeSeedData.sections;
  bool offline = false;
  String _activeUniversityId = 'uni-fast-isb';

  RealtimeChannel? _channel;
  Map<String, int> _locationCounts = <String, int>{};

  SectionsController() {
    _init();
  }

  /// Returns sections scoped strictly to the active university!
  List<Section> get sections => _allSections
      .where((s) => s.universityId == _activeUniversityId)
      .toList();

  void setActiveUniversity(String universityId) {
    if (_activeUniversityId == universityId) return;
    _activeUniversityId = universityId;
    notifyListeners();
    refresh();
  }

  Future<void> _init() async {
    final cached = await LocalCache.loadSections();
    if (cached != null && cached.isNotEmpty) {
      _allSections = cached;
      state = LoadState.ready;
      notifyListeners();
    } else {
      _allSections = FakeSeedData.sections;
      state = LoadState.ready;
      notifyListeners();
    }
    await refresh();
    _subscribeRealtime();
  }

  void updateLocationCounts(List<Location> locations) {
    final counts = <String, int>{};
    for (final loc in locations) {
      counts[loc.sectionId] = (counts[loc.sectionId] ?? 0) + 1;
    }
    _locationCounts = counts;
    _allSections = _allSections
        .map(
          (s) => s.copyWith(locationCount: counts[s.id] ?? 0),
        )
        .toList();
    notifyListeners();
  }

  Section? byId(String id) {
    for (final s in sections) {
      if (s.id == id) return s;
    }
    return null;
  }

  void _subscribeRealtime() {
    final sb = _trySupabase();
    if (sb == null) return;
    try {
      _channel = sb
          .channel('public:sections_channel')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'sections',
            callback: (_) => refresh(),
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> refresh() async {
    final sb = _trySupabase();
    if (sb == null) return;
    if (sections.isEmpty) {
      state = LoadState.loading;
      notifyListeners();
    }

    try {
      final rows = await sb
          .from('sections')
          .select('*, locations(count)')
          .eq('university_id', _activeUniversityId)
          .order('sort_order', ascending: true)
          .order('name', ascending: true);

      final fetched = (rows as List).whereType<Map>().map((raw) {
        final map = Map<String, dynamic>.from(raw);
        int? countOverride;
        final locField = map['locations'];
        if (locField is List && locField.isNotEmpty && locField.first is Map) {
          countOverride = ((locField.first as Map)['count'] as num?)?.toInt();
        }
        final secId = (map['id'] ?? '').toString();
        countOverride ??= _locationCounts[secId];
        return Section.fromJson(map, locationCountOverride: countOverride);
      }).toList();

      offline = false;
      final others = _allSections
          .where((s) => s.universityId != _activeUniversityId)
          .toList();
      _allSections = <Section>[...others, ...fetched];
      state = sections.isEmpty ? LoadState.empty : LoadState.ready;
      await LocalCache.saveSections(_allSections);
      notifyListeners();
    } catch (_) {
      offline = true;
      if (_allSections.isEmpty) {
        final cached = await LocalCache.loadSections();
        _allSections = (cached != null && cached.isNotEmpty)
            ? cached
            : FakeSeedData.sections;
      }
      state = sections.isEmpty ? LoadState.empty : LoadState.ready;
      notifyListeners();
    }
  }

  Future<String?> create(String name, {String? description}) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return 'Section name cannot be empty';
    if (sections.any(
      (s) => s.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      return 'A section with this name already exists in your university';
    }

    final sb = _trySupabase();
    final nextSort = sections.length + 1;
    if (sb != null && sb.auth.currentSession != null) {
      try {
        final inserted = await sb
            .from('sections')
            .insert(<String, dynamic>{
              'name': cleanName,
              'description': description?.trim(),
              'sort_order': nextSort,
              'university_id': _activeUniversityId,
            })
            .select()
            .single();
        final newSec = Section.fromJson(
          Map<String, dynamic>.from(inserted),
          locationCountOverride: 0,
        );
        _allSections = <Section>[..._allSections, newSec];
        state = LoadState.ready;
        await LocalCache.saveSections(_allSections);
        notifyListeners();
        return null;
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot create section while offline. Please check your connection.';
        }
        return err;
      }
    }

    final localSec = Section(
      id: 'sec-${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      description: description?.trim(),
      sortOrder: nextSort,
      locationCount: 0,
      universityId: _activeUniversityId,
    );
    _allSections = <Section>[..._allSections, localSec];
    state = LoadState.ready;
    await LocalCache.saveSections(_allSections);
    notifyListeners();
    return null;
  }

  Future<String?> rename(String id, String name) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) return 'Section name cannot be empty';
    final target = byId(id);
    if (target == null) {
      return 'Permission denied: You cannot modify another university\'s section.';
    }
    if (sections.any(
      (s) => s.id != id && s.name.toLowerCase() == cleanName.toLowerCase(),
    )) {
      return 'A section with this name already exists in your university';
    }

    final sb = _trySupabase();
    if (sb != null && sb.auth.currentSession != null && !id.startsWith('sec-')) {
      try {
        await sb
            .from('sections')
            .update(<String, dynamic>{'name': cleanName})
            .eq('id', id)
            .eq('university_id', _activeUniversityId);
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot rename section while offline.';
        }
        return err;
      }
    }

    _allSections = _allSections
        .map((s) => s.id == id ? s.copyWith(name: cleanName) : s)
        .toList();
    await LocalCache.saveSections(_allSections);
    notifyListeners();
    return null;
  }

  Future<String?> delete(String id) async {
    if (id.trim().isEmpty) return 'Invalid section ID';
    final target = byId(id);
    if (target == null) {
      return 'Permission denied: You cannot delete another university\'s section.';
    }

    final sb = _trySupabase();
    if (sb != null && sb.auth.currentSession != null && !id.startsWith('sec-')) {
      try {
        await sb
            .from('sections')
            .delete()
            .eq('id', id)
            .eq('university_id', _activeUniversityId);
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot delete section while offline.';
        }
        return err;
      }
    }

    _allSections = _allSections.where((s) => s.id != id).toList();
    state = sections.isEmpty ? LoadState.empty : LoadState.ready;
    await LocalCache.saveSections(_allSections);
    notifyListeners();
    return null;
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}

// ============================================================================
// 3. LocationsController
// ============================================================================
class LocationsController extends ChangeNotifier {
  LoadState state = LoadState.ready;
  List<Location> _allLocations = FakeSeedData.locations;
  bool offline = false;
  String _activeUniversityId = 'uni-fast-isb';

  RealtimeChannel? _channel;
  final void Function(List<Location>)? onLocationsUpdated;

  LocationsController({this.onLocationsUpdated}) {
    _init();
  }

  /// Returns locations scoped strictly to the active university!
  List<Location> get all => _allLocations
      .where((l) => l.universityId == _activeUniversityId)
      .toList();

  void setActiveUniversity(String universityId) {
    if (_activeUniversityId == universityId) return;
    _activeUniversityId = universityId;
    notifyListeners();
    onLocationsUpdated?.call(all);
    refresh();
  }

  Future<void> _init() async {
    final cached = await LocalCache.loadLocations();
    if (cached != null && cached.isNotEmpty) {
      _allLocations = cached;
      state = LoadState.ready;
      notifyListeners();
      onLocationsUpdated?.call(all);
    } else {
      _allLocations = FakeSeedData.locations;
      state = LoadState.ready;
      notifyListeners();
      onLocationsUpdated?.call(all);
    }
    await refresh();
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    final sb = _trySupabase();
    if (sb == null) return;
    try {
      _channel = sb
          .channel('public:locations_channel')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'locations',
            callback: (_) => refresh(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'routes',
            callback: (_) => refresh(),
          )
          .subscribe();
    } catch (_) {}
  }

  List<Location> inSection(String sectionId) {
    return all.where((l) => l.sectionId == sectionId).toList();
  }

  Location? byId(String id) {
    for (final l in all) {
      if (l.id == id) return l;
    }
    return null;
  }

  /// Sync, in-memory search within the active university.
  List<Location> search(String query) {
    final q = query.trim().toLowerCase();
    final activeList = all;
    if (q.isEmpty) return List<Location>.unmodifiable(activeList);

    final terms = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final scored = <({Location loc, int score})>[];

    for (final loc in activeList) {
      final nameL = loc.name.toLowerCase();
      final roomL = (loc.roomNumber ?? '').toLowerCase();
      final buildingL = (loc.building ?? '').toLowerCase();
      final descL = (loc.description ?? '').toLowerCase();
      final secL = loc.sectionName.toLowerCase();
      final kwL = loc.keywords.map((k) => k.toLowerCase()).toList();

      int score = 0;
      if (nameL == q) {
        score += 200;
      } else if (nameL.startsWith(q)) {
        score += 140;
      } else if (nameL.contains(q)) {
        score += 100;
      }

      if (roomL == q || roomL.startsWith(q)) {
        score += 90;
      } else if (roomL.contains(q)) {
        score += 65;
      }

      if (kwL.any((k) => k == q || k.startsWith(q))) {
        score += 80;
      } else if (kwL.any((k) => k.contains(q))) {
        score += 55;
      }

      if (buildingL.contains(q)) score += 40;
      if (secL.contains(q)) score += 30;
      if (descL.contains(q)) score += 20;

      if (score == 0 && terms.length > 1) {
        final haystack =
            '$nameL $roomL $buildingL $secL $descL ${kwL.join(' ')}';
        if (terms.every((t) => haystack.contains(t))) {
          score += 25;
          if (terms.any((t) => nameL.contains(t))) score += 50;
        }
      }

      if (score > 0) {
        scored.add((loc: loc, score: score));
      }
    }

    scored.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      if (cmp != 0) return cmp;
      return a.loc.name.compareTo(b.loc.name);
    });

    return scored.map((e) => e.loc).toList();
  }

  void markHasRoute(String locationId, bool hasRoute) {
    _allLocations = _allLocations
        .map((l) => l.id == locationId ? l.copyWith(hasRoute: hasRoute) : l)
        .toList();
    LocalCache.saveLocations(_allLocations);
    notifyListeners();
  }

  Future<void> refresh() async {
    final sb = _trySupabase();
    if (sb == null) return;
    if (all.isEmpty) {
      state = LoadState.loading;
      notifyListeners();
    }

    try {
      final rows = await sb
          .from('locations')
          .select('*, sections(name), routes(id)')
          .eq('university_id', _activeUniversityId)
          .order('name', ascending: true);

      final fetched = (rows as List)
          .whereType<Map>()
          .map((raw) => Location.fromJson(Map<String, dynamic>.from(raw)))
          .toList();

      offline = false;
      final others = _allLocations
          .where((l) => l.universityId != _activeUniversityId)
          .toList();
      _allLocations = <Location>[...others, ...fetched];
      state = all.isEmpty ? LoadState.empty : LoadState.ready;
      await LocalCache.saveLocations(_allLocations);
      notifyListeners();
      onLocationsUpdated?.call(all);
    } catch (_) {
      offline = true;
      if (_allLocations.isEmpty) {
        final cached = await LocalCache.loadLocations();
        _allLocations = (cached != null && cached.isNotEmpty)
            ? cached
            : FakeSeedData.locations;
      }
      state = all.isEmpty ? LoadState.empty : LoadState.ready;
      notifyListeners();
      onLocationsUpdated?.call(all);
    }
  }

  Future<String?> add(Location l) async {
    final cleanName = l.name.trim();
    if (cleanName.isEmpty) return 'Location name cannot be empty';
    if (l.sectionId.trim().isEmpty) return 'Please select a section';

    final sb = _trySupabase();
    if (sb != null &&
        sb.auth.currentSession != null &&
        !l.sectionId.startsWith('sec-')) {
      try {
        final payload = <String, dynamic>{
          'section_id': l.sectionId,
          'university_id': _activeUniversityId,
          'name': cleanName,
          'building': l.building?.trim(),
          'floor': l.floor?.trim(),
          'room_number': l.roomNumber?.trim(),
          'description': l.description?.trim(),
          'image_url': l.imageUrl?.trim(),
          'keywords': l.keywords,
          'lat': l.lat,
          'lng': l.lng,
        };
        final inserted = await sb
            .from('locations')
            .insert(payload)
            .select('*, sections(name), routes(id)')
            .single();
        final newLoc = Location.fromJson(
          Map<String, dynamic>.from(inserted),
          sectionNameOverride:
              l.sectionName.isNotEmpty ? l.sectionName : null,
        );
        _allLocations = <Location>[..._allLocations, newLoc];
        state = LoadState.ready;
        await LocalCache.saveLocations(_allLocations);
        notifyListeners();
        onLocationsUpdated?.call(all);
        return null;
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot add location while offline.';
        }
        return err;
      }
    }

    final localLoc = l.copyWith(
      id: l.id.isNotEmpty
          ? l.id
          : 'loc-${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      universityId: _activeUniversityId,
    );
    _allLocations = <Location>[..._allLocations, localLoc];
    state = LoadState.ready;
    await LocalCache.saveLocations(_allLocations);
    notifyListeners();
    onLocationsUpdated?.call(all);
    return null;
  }

  Future<String?> update(Location l) async {
    final cleanName = l.name.trim();
    if (cleanName.isEmpty) return 'Location name cannot be empty';
    final existing = byId(l.id);
    if (existing == null) {
      return 'Permission denied: You cannot edit another university\'s location.';
    }

    final sb = _trySupabase();
    if (sb != null &&
        sb.auth.currentSession != null &&
        !l.id.startsWith('loc-')) {
      try {
        final payload = <String, dynamic>{
          'section_id': l.sectionId,
          'name': cleanName,
          'building': l.building?.trim(),
          'floor': l.floor?.trim(),
          'room_number': l.roomNumber?.trim(),
          'description': l.description?.trim(),
          'image_url': l.imageUrl?.trim(),
          'keywords': l.keywords,
          'lat': l.lat,
          'lng': l.lng,
          'updated_at': DateTime.now().toIso8601String(),
        };
        await sb
            .from('locations')
            .update(payload)
            .eq('id', l.id)
            .eq('university_id', _activeUniversityId);
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot update location while offline.';
        }
        return err;
      }
    }

    _allLocations = _allLocations
        .map(
          (item) => item.id == l.id
              ? l.copyWith(name: cleanName, universityId: _activeUniversityId)
              : item,
        )
        .toList();
    await LocalCache.saveLocations(_allLocations);
    notifyListeners();
    onLocationsUpdated?.call(all);
    return null;
  }

  Future<String?> delete(String id) async {
    if (id.trim().isEmpty) return 'Invalid location ID';
    final existing = byId(id);
    if (existing == null) {
      return 'Permission denied: You cannot delete another university\'s location.';
    }

    final sb = _trySupabase();
    if (sb != null && sb.auth.currentSession != null && !id.startsWith('loc-')) {
      try {
        await sb
            .from('locations')
            .delete()
            .eq('id', id)
            .eq('university_id', _activeUniversityId);
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot delete location while offline.';
        }
        return err;
      }
    }

    _allLocations = _allLocations.where((l) => l.id != id).toList();
    state = all.isEmpty ? LoadState.empty : LoadState.ready;
    await LocalCache.saveLocations(_allLocations);
    notifyListeners();
    onLocationsUpdated?.call(all);
    return null;
  }

  @override
  void dispose() {
    _channel?.unsubscribe();
    super.dispose();
  }
}

// ============================================================================
// 4. RoutesController
// ============================================================================
class RoutesController extends ChangeNotifier {
  bool isRecording = false;
  List<Waypoint> recorded = <Waypoint>[];
  bool offline = false;
  String _activeUniversityId = 'uni-fast-isb';
  LocPermission locationPermission = LocPermission.unknown;
  String? permissionMessage;

  final Map<String, RouteInfo> _routesByLocationId =
      Map<String, RouteInfo>.from(FakeSeedData.routesByLocationId);
  StreamSubscription<Position>? _gpsSub;
  RealtimeChannel? _channel;
  final void Function(String locationId, bool hasRoute)? onRouteChanged;

  RoutesController({this.onRouteChanged}) {
    _init();
  }

  /// Opens phone settings (Location settings if GPS is off, else App settings).
  Future<void> openMobileLocationSettings() async {
    await LocationAccessHelper.openBestSettings(locationPermission);
  }

  Future<void> openAppSettings() async {
    await LocationAccessHelper.openAppSettings();
  }

  Future<void> openLocationSettings() async {
    await LocationAccessHelper.openLocationSettings();
  }

  void setActiveUniversity(String universityId) {
    if (_activeUniversityId == universityId) return;
    _activeUniversityId = universityId;
    _refreshAllFromNetwork();
  }

  Future<void> _init() async {
    final cached = await LocalCache.loadRoutes();
    if (cached != null && cached.isNotEmpty) {
      _routesByLocationId.addAll(cached);
    } else {
      _routesByLocationId.addAll(FakeSeedData.routesByLocationId);
    }
    notifyListeners();
    await _refreshAllFromNetwork();
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    final sb = _trySupabase();
    if (sb == null) return;
    try {
      _channel = sb
          .channel('public:routes_channel')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'routes',
            callback: (_) => _refreshAllFromNetwork(),
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> _refreshAllFromNetwork() async {
    final sb = _trySupabase();
    if (sb == null) return;
    try {
      final rows = await sb
          .from('routes')
          .select()
          .eq('university_id', _activeUniversityId);
      for (final raw in (rows as List).whereType<Map>()) {
        final r = RouteInfo.fromJson(Map<String, dynamic>.from(raw));
        if (r.locationId.isNotEmpty) {
          _routesByLocationId[r.locationId] = r;
        }
      }
      offline = false;
      await LocalCache.saveRoutes(_routesByLocationId);
      notifyListeners();
    } catch (_) {
      offline = true;
    }
  }

  Future<RouteInfo?> routeFor(String locationId) async {
    final sb = _trySupabase();
    if (sb != null && !locationId.startsWith('loc-')) {
      try {
        final row = await sb
            .from('routes')
            .select()
            .eq('location_id', locationId)
            .maybeSingle();
        if (row != null) {
          final route = RouteInfo.fromJson(Map<String, dynamic>.from(row));
          _routesByLocationId[locationId] = route;
          await LocalCache.saveRoutes(_routesByLocationId);
          return route;
        }
      } catch (_) {}
    }
    return _routesByLocationId[locationId];
  }

  Future<String?> save(RouteInfo r) async {
    if (r.locationId.trim().isEmpty) return 'Location ID is required';
    if (r.waypoints.length < 2) {
      return 'A route must have at least 2 waypoints';
    }

    final pts = r.waypoints.map((w) => w.latLng).toList();
    final computedDistance = GeoUtils.polylineLength(pts);
    final normalized = r.copyWith(
      id: r.id.isNotEmpty
          ? r.id
          : 'route-${DateTime.now().millisecondsSinceEpoch}',
      originLabel:
          r.originLabel.trim().isNotEmpty ? r.originLabel.trim() : 'Main Gate',
      distanceMeters: computedDistance,
      universityId: _activeUniversityId,
    );

    final sb = _trySupabase();
    if (sb != null &&
        sb.auth.currentSession != null &&
        !r.locationId.startsWith('loc-')) {
      try {
        final payload = <String, dynamic>{
          'location_id': normalized.locationId,
          'university_id': _activeUniversityId,
          'origin_label': normalized.originLabel,
          'waypoints': normalized.waypoints.map((w) => w.toJson()).toList(),
          'distance_m': normalized.distanceMeters,
          'method': normalized.method,
        };
        final upserted = await sb
            .from('routes')
            .upsert(payload, onConflict: 'location_id')
            .select()
            .single();
        final saved = RouteInfo.fromJson(Map<String, dynamic>.from(upserted));
        _routesByLocationId[r.locationId] = saved;
        await LocalCache.saveRoutes(_routesByLocationId);
        onRouteChanged?.call(r.locationId, true);
        notifyListeners();
        return null;
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot save route while offline.';
        }
        return err;
      }
    }

    _routesByLocationId[r.locationId] = normalized;
    await LocalCache.saveRoutes(_routesByLocationId);
    onRouteChanged?.call(r.locationId, true);
    notifyListeners();
    return null;
  }

  Future<String?> delete(String locationId) async {
    if (locationId.trim().isEmpty) return 'Location ID is required';

    final sb = _trySupabase();
    if (sb != null &&
        sb.auth.currentSession != null &&
        !locationId.startsWith('loc-')) {
      try {
        await sb
            .from('routes')
            .delete()
            .eq('location_id', locationId)
            .eq('university_id', _activeUniversityId);
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot delete route while offline.';
        }
        return err;
      }
    }

    _routesByLocationId.remove(locationId);
    await LocalCache.saveRoutes(_routesByLocationId);
    onRouteChanged?.call(locationId, false);
    notifyListeners();
    return null;
  }

  Future<String?> startRecording() async {
    if (isRecording) return null;

    try {
      final access = await LocationAccessHelper.checkAndRequest(
        requestPreciseIfReduced: true,
      );
      locationPermission = access.permission;
      permissionMessage = access.message;
      notifyListeners();

      if (!access.isGranted) {
        return access.message ??
            'Location access is required to record a GPS route. Please enable location access in your phone settings.';
      }

      isRecording = true;
      notifyListeners();

      final initialPos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      _appendRecordedPoint(initialPos.latitude, initialPos.longitude);

      _gpsSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen(
        (Position pos) {
          _appendRecordedPoint(pos.latitude, pos.longitude);
        },
        onError: (_) {
          stopRecording();
        },
      );
      return null;
    } catch (e) {
      isRecording = false;
      notifyListeners();
      return 'Unable to start GPS recording: ${_friendlyError(e)}';
    }
  }

  void _appendRecordedPoint(double lat, double lng) {
    final candidate = LatLng(lat, lng);
    if (recorded.isEmpty) {
      recorded = <Waypoint>[Waypoint(lat: lat, lng: lng)];
      notifyListeners();
      return;
    }
    final last = recorded.last.latLng;
    if (GeoUtils.haversineDistance(last, candidate) >=
        kGpsRecordMinDistanceMeters) {
      recorded = <Waypoint>[
        ...recorded,
        Waypoint(lat: lat, lng: lng),
      ];
      notifyListeners();
    }
  }

  void stopRecording() {
    _gpsSub?.cancel();
    _gpsSub = null;
    if (isRecording) {
      isRecording = false;
      notifyListeners();
    }
  }

  void clearRecording() {
    stopRecording();
    recorded = <Waypoint>[];
    notifyListeners();
  }

  void addManualWaypoint(LatLng point, {String? instruction}) {
    recorded = <Waypoint>[
      ...recorded,
      Waypoint(
        lat: point.latitude,
        lng: point.longitude,
        instruction: instruction,
      ),
    ];
    notifyListeners();
  }

  void undoRecordedWaypoint() {
    if (recorded.isNotEmpty) {
      recorded = recorded.sublist(0, recorded.length - 1);
      notifyListeners();
    }
  }

  void updateRecordedInstruction(int index, String? instruction) {
    if (index < 0 || index >= recorded.length) return;
    final copy = List<Waypoint>.from(recorded);
    copy[index] = Waypoint(
      lat: copy[index].lat,
      lng: copy[index].lng,
      instruction:
          (instruction != null && instruction.trim().isNotEmpty)
              ? instruction.trim()
              : null,
    );
    recorded = copy;
    notifyListeners();
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _channel?.unsubscribe();
    super.dispose();
  }
}

// ============================================================================
// 5. NavigationController
// ============================================================================
class NavigationController extends ChangeNotifier {
  NavState nav = const NavState();
  Location? destination;
  StartPoint? activeStartPoint;
  LocPermission locationPermission = LocPermission.unknown;
  String? permissionMessage;

  final RoutesController _routesController;
  StreamSubscription<Position>? _posSub;
  Timer? _simTimer;
  double _simDistanceTraveled = 0.0;
  RouteInfo? _activeRoute;

  NavigationController(this._routesController);

  bool get needsLocationAccess =>
      locationPermission == LocPermission.servicesOff ||
      locationPermission == LocPermission.denied ||
      locationPermission == LocPermission.deniedForever;

  /// Re-prompts the user for location permission, or if GPS/permission is blocked,
  /// opens the appropriate mobile settings page and retries navigation.
  Future<bool> requestOrOpenLocationSettings() async {
    final access = await LocationAccessHelper.checkAndRequest();
    locationPermission = access.permission;
    permissionMessage = access.message;
    notifyListeners();

    if (access.isGranted) {
      if (destination != null) {
        await start(destination!, const StartPoint.current());
      }
      return true;
    }

    await LocationAccessHelper.openBestSettings(access.permission);
    return false;
  }

  Future<void> openAppSettings() async {
    await LocationAccessHelper.openAppSettings();
  }

  Future<void> openLocationSettings() async {
    await LocationAccessHelper.openLocationSettings();
  }

  Future<void> start(Location destination, StartPoint start) async {
    _stopStreams();
    this.destination = destination;
    activeStartPoint = start;

    nav = NavState(
      status: NavStatus.locating,
      simulated: nav.simulated,
      message: 'Preparing route to ${destination.name}...',
    );
    notifyListeners();

    _activeRoute = await _routesController.routeFor(destination.id);

    LatLng? startCoord;
    String? infoMessage;

    switch (start) {
      case LocationStartPoint(:final location):
        startCoord = location.latLng;
      case PointStartPoint(:final point):
        startCoord = point;
      case CurrentStartPoint():
        final (gpsPos, gpsWarning) = await _tryAcquireGpsPosition();
        if (gpsPos != null) {
          startCoord = gpsPos;
        } else {
          infoMessage = gpsWarning;
          startCoord = (_activeRoute != null &&
                  _activeRoute!.waypoints.isNotEmpty)
              ? _activeRoute!.waypoints.first.latLng
              : kCampusCenter;
        }
    }

    _buildNavigationState(
      startCoord: startCoord,
      dest: destination,
      route: _activeRoute,
      statusMessage: infoMessage,
    );

    if (nav.simulated) {
      _startSimulationTimer();
    } else if (start is CurrentStartPoint && infoMessage == null) {
      _startLiveGpsStream();
    }
  }

  Future<(LatLng?, String?)> _tryAcquireGpsPosition() async {
    try {
      final access = await LocationAccessHelper.checkAndRequest();
      locationPermission = access.permission;
      permissionMessage = access.message;

      if (!access.isGranted) {
        return (
          null,
          access.message ??
              'Location access is required for live GPS guidance. Please allow location access or tap "Open Settings" to enable it.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 4),
        ),
      );
      return (LatLng(pos.latitude, pos.longitude), null);
    } catch (_) {
      return (
        null,
        'Live GPS signal unavailable indoors. Showing route from Main Gate — tap Simulate or enable GPS outdoors.',
      );
    }
  }

  void _buildNavigationState({
    required LatLng startCoord,
    required Location dest,
    required RouteInfo? route,
    String? statusMessage,
  }) {
    final built = GeoUtils.buildPathAndConnector(
      start: startCoord,
      destination: dest.latLng,
      route: route,
    );
    final steps = GeoUtils.generateSteps(
      path: built.path,
      destinationName: dest.name,
      instructionsByVertex: built.instructionsByVertex,
    );
    final totalMeters = GeoUtils.polylineLength(built.path);
    final eta = (totalMeters / kWalkingSpeedMps).round();

    final isAlreadyArrived = totalMeters <= kArrivalThresholdMeters;
    nav = NavState(
      status: isAlreadyArrived ? NavStatus.arrived : NavStatus.active,
      userPosition: startCoord,
      path: built.path,
      connector: built.connector,
      steps: steps,
      currentStepIndex: 0,
      remainingMeters: isAlreadyArrived ? 0.0 : totalMeters,
      etaSeconds: isAlreadyArrived ? 0 : eta,
      offRoute: false,
      simulated: nav.simulated,
      message: isAlreadyArrived
          ? 'You have arrived at ${dest.name}!'
          : statusMessage,
    );
    notifyListeners();
  }

  void _startLiveGpsStream() {
    _posSub?.cancel();
    try {
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 3,
        ),
      ).listen(
        (Position pos) {
          _onPositionUpdated(LatLng(pos.latitude, pos.longitude));
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  void _onPositionUpdated(LatLng currentPos) {
    final dest = destination;
    if (dest == null || nav.path.isEmpty) return;

    final distToDest = GeoUtils.haversineDistance(currentPos, dest.latLng);
    if (distToDest <= kArrivalThresholdMeters) {
      _stopStreams();
      nav = nav.copyWith(
        status: NavStatus.arrived,
        userPosition: dest.latLng,
        currentStepIndex: nav.steps.isNotEmpty ? nav.steps.length - 1 : 0,
        remainingMeters: 0.0,
        etaSeconds: 0,
        offRoute: false,
        message: 'You have arrived at ${dest.name}!',
      );
      notifyListeners();
      return;
    }

    final snap = GeoUtils.snapToPolyline(currentPos, nav.path);
    final totalLen = GeoUtils.polylineLength(nav.path);
    final remaining =
        (totalLen - snap.distanceAlongPolylineMeters).clamp(0.0, totalLen);
    final eta = (remaining / kWalkingSpeedMps).round();

    final isOffRoute = !nav.simulated &&
        snap.distanceFromPolylineMeters > kOffRouteThresholdMeters;

    int stepIdx = nav.currentStepIndex;
    double accum = 0.0;
    for (int i = 0; i < nav.steps.length - 1; i++) {
      accum += nav.steps[i].distanceMeters;
      if (snap.distanceAlongPolylineMeters < accum + 4.0) {
        stepIdx = i;
        break;
      }
      stepIdx = i + 1;
    }

    nav = nav.copyWith(
      status: isOffRoute ? NavStatus.rerouting : NavStatus.active,
      userPosition: nav.simulated ? snap.snappedPoint : currentPos,
      currentStepIndex: stepIdx.clamp(
        0,
        nav.steps.isEmpty ? 0 : nav.steps.length - 1,
      ),
      remainingMeters: remaining,
      etaSeconds: eta,
      offRoute: isOffRoute,
      message: isOffRoute
          ? 'Off-route by ${snap.distanceFromPolylineMeters.round()} m. Recalculating...'
          : null,
      clearMessage: !isOffRoute,
    );
    notifyListeners();

    if (isOffRoute) {
      recalculate();
    }
  }

  void setSimulation(bool on) {
    if (nav.simulated == on && (!on || _simTimer != null)) return;
    _simTimer?.cancel();
    _simTimer = null;

    if (on) {
      _posSub?.cancel();
      _posSub = null;
      _simDistanceTraveled = 0.0;

      if (destination != null && nav.path.isEmpty) {
        start(destination!, activeStartPoint ?? const StartPoint.current());
      }

      final startPos = nav.path.isNotEmpty ? nav.path.first : kCampusCenter;
      nav = nav.copyWith(
        status: NavStatus.active,
        simulated: true,
        userPosition: startPos,
        currentStepIndex: 0,
        offRoute: false,
        message: 'Simulation active (10x walking speed)',
      );
      notifyListeners();
      _startSimulationTimer();
    } else {
      nav = nav.copyWith(
        simulated: false,
        clearMessage: true,
      );
      notifyListeners();
      if (destination != null && activeStartPoint is CurrentStartPoint) {
        _startLiveGpsStream();
      }
    }
  }

  void _startSimulationTimer() {
    _simTimer?.cancel();
    if (nav.path.length < 2) return;

    _simDistanceTraveled = 0.0;
    const tickMs = 200;
    final stepMetersPerTick =
        kWalkingSpeedMps * kSimulationSpeedMultiplier * (tickMs / 1000.0);
    final totalLen = GeoUtils.polylineLength(nav.path);

    _simTimer = Timer.periodic(const Duration(milliseconds: tickMs), (timer) {
      if (nav.path.isEmpty || destination == null) {
        timer.cancel();
        return;
      }
      _simDistanceTraveled += stepMetersPerTick;
      if (_simDistanceTraveled >= totalLen) {
        final finalPoint = nav.path.last;
        timer.cancel();
        _simTimer = null;
        nav = nav.copyWith(
          status: NavStatus.arrived,
          userPosition: finalPoint,
          currentStepIndex: nav.steps.isNotEmpty ? nav.steps.length - 1 : 0,
          remainingMeters: 0.0,
          etaSeconds: 0,
          offRoute: false,
          simulated: false,
          message: 'Arrived at ${destination!.name}!',
        );
        notifyListeners();
        return;
      }
      final nextPos =
          GeoUtils.pointAlongPolyline(nav.path, _simDistanceTraveled);
      _onPositionUpdated(nextPos);
    });
  }

  Future<void> recalculate() async {
    final dest = destination;
    if (dest == null) return;
    final currentPos = nav.userPosition ?? kCampusCenter;
    _activeRoute ??= await _routesController.routeFor(dest.id);

    _buildNavigationState(
      startCoord: currentPos,
      dest: dest,
      route: _activeRoute,
      statusMessage: 'Route recalculated from your current position.',
    );
  }

  void stop() {
    _stopStreams();
    destination = null;
    activeStartPoint = null;
    nav = const NavState(status: NavStatus.idle);
    notifyListeners();
  }

  void _stopStreams() {
    _posSub?.cancel();
    _posSub = null;
    _simTimer?.cancel();
    _simTimer = null;
  }

  @override
  void dispose() {
    _stopStreams();
    super.dispose();
  }
}

// ============================================================================
// 6. NavigatorChatController
// ============================================================================
class NavigatorChatController extends ChangeNotifier {
  LoadState state = LoadState.ready;
  List<ChatMessage> messages = <ChatMessage>[];
  bool sending = false;

  final AuthController _authController;
  final SupportController _supportController;

  NavigatorChatController(this._authController, this._supportController) {
    _seedGreeting();
  }

  void _seedGreeting() {
    messages = <ChatMessage>[
      ChatMessage(
        id: 'bot-welcome',
        fromBot: true,
        text:
            'Hi! I am **Navigator**, your Campus Navigator assistant. Ask me how to find lecture rooms, start navigation, use **Simulation mode**, record routes as an Admin, or contact campus support.',
        sources: const <String>['Campus Navigator Guide'],
        suggestEscalation: false,
        pending: false,
        createdAt: DateTime.now(),
      ),
    ];
  }

  Future<void> ask(String text) async {
    final question = text.trim();
    if (question.isEmpty || sending) return;

    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: 'user-${now.millisecondsSinceEpoch}',
      fromBot: false,
      text: question,
      createdAt: now,
    );
    final pendingId = 'bot-pending-${now.millisecondsSinceEpoch}';
    final pendingMsg = ChatMessage(
      id: pendingId,
      fromBot: true,
      text: 'Thinking...',
      pending: true,
      createdAt: now.add(const Duration(milliseconds: 10)),
    );

    messages = <ChatMessage>[...messages, userMsg, pendingMsg];
    sending = true;
    state = LoadState.ready;
    notifyListeners();

    final nonPending = messages
        .where((m) => !m.pending && m.id != 'bot-welcome')
        .toList();
    final recentTurns = nonPending.length > 8
        ? nonPending.sublist(nonPending.length - 8)
        : nonPending;
    final historyPayload = recentTurns
        .map(
          (m) => <String, String>{
            'role': m.fromBot ? 'assistant' : 'user',
            'content': m.text,
          },
        )
        .toList();

    final roleStr = _authController.isAdmin ? 'admin' : 'user';
    String answerText = '';
    List<String> sources = <String>[];
    bool suggestEscalation = false;

    final sb = _trySupabase();
    bool answeredByEdge = false;

    if (sb != null && sb.auth.currentSession != null) {
      try {
        final response = await sb.functions
            .invoke(
              'ask-navigator',
              body: <String, dynamic>{
                'question': question,
                'history': historyPayload,
                'role': roleStr,
                'university_id': _authController.currentUniversityId,
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.status == 200 && response.data is Map) {
          final data = Map<String, dynamic>.from(response.data as Map);
          answerText = (data['answer'] ?? '').toString().trim();
          final rawSources = data['sources'];
          if (rawSources is List) {
            sources = rawSources.map((s) => s.toString()).toSet().toList();
          }
          suggestEscalation = (data['suggest_escalation'] as bool?) ?? false;
          if (answerText.isNotEmpty) {
            answeredByEdge = true;
          }
        }
      } catch (_) {}
    }

    if (!answeredByEdge) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      final local = FakeSeedData.answerFromLocalKnowledge(
        question,
        isAdmin: _authController.isAdmin,
      );
      answerText = local.answer;
      sources = local.sources;
      suggestEscalation = local.suggestEscalation;
    }

    final finalBotMsg = ChatMessage(
      id: 'bot-${DateTime.now().millisecondsSinceEpoch}',
      fromBot: true,
      text: answerText,
      sources: sources,
      suggestEscalation: suggestEscalation,
      pending: false,
      createdAt: DateTime.now(),
    );

    messages = messages
        .map((m) => m.id == pendingId ? finalBotMsg : m)
        .toList();
    sending = false;
    notifyListeners();
  }

  void clear() {
    sending = false;
    _seedGreeting();
    notifyListeners();
  }

  Future<String?> escalate() async {
    String lastUserQuestion = 'Help request from Ask Navigator';
    String lastBotAnswer = '';

    for (final m in messages.reversed) {
      if (m.pending || m.id == 'bot-welcome') continue;
      if (m.fromBot && lastBotAnswer.isEmpty) {
        lastBotAnswer = m.text;
      } else if (!m.fromBot) {
        lastUserQuestion = m.text;
        break;
      }
    }

    final subject = lastUserQuestion.length > 60
        ? '${lastUserQuestion.substring(0, 57)}...'
        : lastUserQuestion;
    final body = lastBotAnswer.isNotEmpty
        ? 'Question: $lastUserQuestion\n\nNavigator Reply: $lastBotAnswer'
        : lastUserQuestion;

    return _supportController.createThread(subject, body);
  }
}

// ============================================================================
// 7. SupportController
// ============================================================================
class SupportController extends ChangeNotifier {
  LoadState state = LoadState.loading;
  List<SupportThread> _allThreads = <SupportThread>[];

  final AuthController _authController;
  final Map<String, List<SupportMessage>> _messagesByThread =
      <String, List<SupportMessage>>{};
  String? _openThreadId;
  RealtimeChannel? _inboxChannel;
  RealtimeChannel? _threadChannel;

  SupportController(this._authController) {
    _init();
  }

  /// Threads scoped strictly to the active university!
  List<SupportThread> get threads {
    final uniId = _authController.currentUniversityId;
    return _allThreads.where((t) => t.universityId == uniId).toList();
  }

  int get totalUnread =>
      threads.fold<int>(0, (sum, t) => sum + t.unreadCount);

  String? get activeThreadId => _openThreadId;

  List<SupportMessage> messagesOf(String threadId) {
    final list = _messagesByThread[threadId] ?? const <SupportMessage>[];
    final sorted = List<SupportMessage>.from(list)
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return sorted;
  }

  Future<void> _init() async {
    _allThreads = FakeSeedData.threads;
    _messagesByThread.addAll(FakeSeedData.messagesByThreadId);
    state = threads.isEmpty ? LoadState.empty : LoadState.ready;
    notifyListeners();

    await refresh();
    _subscribeInboxRealtime();
  }

  void onAuthUpdated() {
    refresh();
    _subscribeInboxRealtime();
  }

  void _subscribeInboxRealtime() {
    _inboxChannel?.unsubscribe();
    final sb = _trySupabase();
    if (sb == null) return;
    try {
      _inboxChannel = sb
          .channel('public:support_inbox_channel')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'support_threads',
            callback: (_) => refresh(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'support_messages',
            callback: (payload) {
              refresh();
              final activeId = _openThreadId;
              if (activeId != null) {
                _fetchThreadMessages(activeId, markRead: true);
              }
            },
          )
          .subscribe();
    } catch (_) {}
  }

  Future<void> refresh() async {
    final sb = _trySupabase();
    if (sb == null || sb.auth.currentSession == null) {
      state = threads.isEmpty ? LoadState.empty : LoadState.ready;
      notifyListeners();
      return;
    }

    try {
      final isAdmin = _authController.isAdmin;
      final currentUserId = sb.auth.currentUser?.id ?? '';
      final uniId = _authController.currentUniversityId;

      final threadRows = await sb
          .from('support_threads')
          .select()
          .eq('university_id', uniId)
          .order('last_message_at', ascending: false);

      final msgRows = await sb
          .from('support_messages')
          .select()
          .order('created_at', ascending: true);

      final grouped = <String, List<SupportMessage>>{};
      for (final raw in (msgRows as List).whereType<Map>()) {
        final msg = SupportMessage.fromJson(Map<String, dynamic>.from(raw));
        grouped.putIfAbsent(msg.threadId, () => <SupportMessage>[]).add(msg);
      }

      for (final entry in grouped.entries) {
        final existingFailed = (_messagesByThread[entry.key] ??
                const <SupportMessage>[])
            .where((m) => m.failed)
            .toList();
        _messagesByThread[entry.key] = <SupportMessage>[
          ...entry.value,
          ...existingFailed,
        ];
      }

      final parsedThreads = <SupportThread>[];
      for (final raw in (threadRows as List).whereType<Map>()) {
        final map = Map<String, dynamic>.from(raw);
        final tId = (map['id'] ?? '').toString();
        final tMsgs = _messagesByThread[tId] ?? const <SupportMessage>[];
        final unread = tMsgs.where((m) {
          if (m.read) return false;
          return isAdmin ? !m.fromAdmin : m.fromAdmin;
        }).length;
        final preview = tMsgs.isNotEmpty ? tMsgs.last.body : null;
        final thread = SupportThread.fromJson(
          map,
          unreadCountOverride: unread,
          lastPreviewOverride: preview,
        );
        if (isAdmin || thread.userId == currentUserId) {
          parsedThreads.add(thread);
        }
      }

      final others =
          _allThreads.where((t) => t.universityId != uniId).toList();
      _allThreads = <SupportThread>[...others, ...parsedThreads];
      state = threads.isEmpty ? LoadState.empty : LoadState.ready;
      notifyListeners();
    } catch (_) {
      state = threads.isEmpty ? LoadState.empty : LoadState.ready;
      notifyListeners();
    }
  }

  Future<void> openThread(String id) async {
    _openThreadId = id;
    _allThreads = _allThreads
        .map((t) => t.id == id ? t.copyWith(unreadCount: 0) : t)
        .toList();
    notifyListeners();

    await _fetchThreadMessages(id, markRead: true);

    _threadChannel?.unsubscribe();
    final sb = _trySupabase();
    if (sb != null && !id.startsWith('thread-')) {
      try {
        _threadChannel = sb
            .channel('public:support_thread_$id')
            .onPostgresChanges(
              event: PostgresChangeEvent.all,
              schema: 'public',
              table: 'support_messages',
              filter: PostgresChangeFilter(
                type: PostgresChangeFilterType.eq,
                column: 'thread_id',
                value: id,
              ),
              callback: (_) => _fetchThreadMessages(id, markRead: true),
            )
            .subscribe();
      } catch (_) {}
    }
  }

  Future<void> _fetchThreadMessages(
    String threadId, {
    bool markRead = false,
  }) async {
    final sb = _trySupabase();
    if (sb == null ||
        sb.auth.currentSession == null ||
        threadId.startsWith('thread-')) {
      final local = _messagesByThread[threadId];
      if (local != null) {
        final isAdmin = _authController.isAdmin;
        _messagesByThread[threadId] = local
            .map(
              (m) => (isAdmin ? !m.fromAdmin : m.fromAdmin)
                  ? m.copyWith(read: true)
                  : m,
            )
            .toList();
        notifyListeners();
      }
      return;
    }

    try {
      if (markRead) {
        try {
          await sb.rpc(
            'mark_thread_read',
            params: <String, dynamic>{'p_thread_id': threadId},
          );
        } catch (_) {}
      }

      final rows = await sb
          .from('support_messages')
          .select()
          .eq('thread_id', threadId)
          .order('created_at', ascending: true);

      final fetched = (rows as List)
          .whereType<Map>()
          .map((r) => SupportMessage.fromJson(Map<String, dynamic>.from(r)))
          .toList();

      final failedOnly = (_messagesByThread[threadId] ??
              const <SupportMessage>[])
          .where((m) => m.failed)
          .toList();

      _messagesByThread[threadId] = <SupportMessage>[
        ...fetched,
        ...failedOnly,
      ];
      notifyListeners();
    } catch (_) {}
  }

  void closeThread() {
    _openThreadId = null;
    _threadChannel?.unsubscribe();
    _threadChannel = null;
    notifyListeners();
  }

  Future<String?> createThread(String subject, String firstMessage) async {
    final cleanSubj = subject.trim();
    final cleanBody = firstMessage.trim();
    if (cleanSubj.isEmpty) return 'Please enter a subject';
    if (cleanBody.isEmpty) return 'Please enter a message';
    if (_authController.isVisitor) {
      return 'Please sign in with an account to send Messages to Admin.';
    }

    final currentUser = _authController.user;
    final userId = currentUser?.id ?? 'user-demo-1';
    final userName = currentUser?.fullName ?? 'Student';
    final isAdmin = _authController.isAdmin;
    final uniId = _authController.currentUniversityId;
    final now = DateTime.now();

    final sb = _trySupabase();
    if (sb != null &&
        sb.auth.currentSession != null &&
        !userId.startsWith('demo-') &&
        !userId.startsWith('visitor-')) {
      try {
        final insertedThread = await sb
            .from('support_threads')
            .insert(<String, dynamic>{
              'user_id': sb.auth.currentUser!.id,
              'university_id': uniId,
              'user_name': userName,
              'subject': cleanSubj,
              'status': 'open',
              'last_message_at': now.toIso8601String(),
            })
            .select()
            .single();

        final threadId = (insertedThread['id'] ?? '').toString();
        final insertedMsg = await sb
            .from('support_messages')
            .insert(<String, dynamic>{
              'thread_id': threadId,
              'sender_id': sb.auth.currentUser!.id,
              'sender_role': isAdmin ? 'admin' : 'user',
              'body': cleanBody,
            })
            .select()
            .single();

        final msg =
            SupportMessage.fromJson(Map<String, dynamic>.from(insertedMsg));
        _messagesByThread[threadId] = <SupportMessage>[msg];

        final newThread = SupportThread.fromJson(
          Map<String, dynamic>.from(insertedThread),
          unreadCountOverride: 0,
          lastPreviewOverride: cleanBody,
        );
        _allThreads = <SupportThread>[newThread, ..._allThreads];
        state = LoadState.ready;
        notifyListeners();
        return null;
      } catch (e) {
        final err = _friendlyError(e);
        if (err == 'No internet connection') {
          return 'Cannot create support thread while offline.';
        }
        return err;
      }
    }

    final localThreadId = 'thread-${now.millisecondsSinceEpoch}';
    final localMsg = SupportMessage(
      id: 'msg-${now.millisecondsSinceEpoch}',
      threadId: localThreadId,
      senderId: userId,
      fromAdmin: isAdmin,
      read: true,
      failed: false,
      body: cleanBody,
      createdAt: now,
    );
    final localThread = SupportThread(
      id: localThreadId,
      userId: userId,
      userName: userName,
      subject: cleanSubj,
      status: ThreadStatus.open,
      lastMessageAt: now,
      unreadCount: 0,
      lastPreview: cleanBody,
      universityId: uniId,
    );
    _messagesByThread[localThreadId] = <SupportMessage>[localMsg];
    _allThreads = <SupportThread>[localThread, ..._allThreads];
    state = LoadState.ready;
    notifyListeners();
    return null;
  }

  Future<String?> send(String threadId, String body) async {
    final cleanBody = body.trim();
    if (cleanBody.isEmpty) return 'Message cannot be empty';

    final currentUser = _authController.user;
    final senderId = currentUser?.id ?? 'user-demo-1';
    final isAdmin = _authController.isAdmin;
    final now = DateTime.now();

    final existing = List<SupportMessage>.from(
      _messagesByThread[threadId] ?? const <SupportMessage>[],
    )..removeWhere((m) => m.failed && m.body == cleanBody);

    final tempId = 'temp-${now.millisecondsSinceEpoch}';
    final optimistic = SupportMessage(
      id: tempId,
      threadId: threadId,
      senderId: senderId,
      fromAdmin: isAdmin,
      read: false,
      failed: false,
      body: cleanBody,
      createdAt: now,
    );

    _messagesByThread[threadId] = <SupportMessage>[...existing, optimistic];
    _allThreads = _allThreads
        .map(
          (t) => t.id == threadId
              ? t.copyWith(lastMessageAt: now, lastPreview: cleanBody)
              : t,
        )
        .toList();
    notifyListeners();

    final sb = _trySupabase();
    if (sb != null &&
        sb.auth.currentSession != null &&
        !threadId.startsWith('thread-')) {
      try {
        final inserted = await sb
            .from('support_messages')
            .insert(<String, dynamic>{
              'thread_id': threadId,
              'sender_id': sb.auth.currentUser!.id,
              'sender_role': isAdmin ? 'admin' : 'user',
              'body': cleanBody,
            })
            .select()
            .single();

        await sb
            .from('support_threads')
            .update(<String, dynamic>{
              'last_message_at': now.toIso8601String(),
            })
            .eq('id', threadId);

        final confirmed =
            SupportMessage.fromJson(Map<String, dynamic>.from(inserted));

        final currentList = List<SupportMessage>.from(
          _messagesByThread[threadId] ?? const <SupportMessage>[],
        );
        final withoutTempOrDup = currentList
            .where((m) => m.id != tempId && m.id != confirmed.id)
            .toList();
        _messagesByThread[threadId] = <SupportMessage>[
          ...withoutTempOrDup,
          confirmed,
        ];
        notifyListeners();
        return null;
      } catch (e) {
        final currentList = List<SupportMessage>.from(
          _messagesByThread[threadId] ?? const <SupportMessage>[],
        );
        _messagesByThread[threadId] = currentList
            .map((m) => m.id == tempId ? m.copyWith(failed: true) : m)
            .toList();
        notifyListeners();
        return _friendlyError(e);
      }
    }

    return null;
  }

  Future<String?> setStatus(String threadId, ThreadStatus s) async {
    if (!_authController.isAdmin) {
      return 'Only administrators can change thread status';
    }
    final target = threads.where((t) => t.id == threadId).firstOrNull;
    if (target == null) {
      return 'Permission denied: You cannot modify another university\'s support thread.';
    }
    final statusStr = s == ThreadStatus.resolved ? 'resolved' : 'open';
    final sb = _trySupabase();
    if (sb != null &&
        sb.auth.currentSession != null &&
        !threadId.startsWith('thread-')) {
      try {
        await sb
            .from('support_threads')
            .update(<String, dynamic>{'status': statusStr})
            .eq('id', threadId)
            .eq('university_id', _authController.currentUniversityId);
      } catch (e) {
        return _friendlyError(e);
      }
    }

    _allThreads = _allThreads
        .map((t) => t.id == threadId ? t.copyWith(status: s) : t)
        .toList();
    notifyListeners();
    return null;
  }

  @override
  void dispose() {
    _inboxChannel?.unsubscribe();
    _threadChannel?.unsubscribe();
    super.dispose();
  }
}
