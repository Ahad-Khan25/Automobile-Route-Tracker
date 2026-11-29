import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config.dart';
import '../../state/controllers.dart';
import '../intro/widgets/pastel_wave_backdrop.dart';
import '../theme/campus_theme.dart';
import 'widgets/auth_components.dart';

/// Structured model for each of the 19 university registration requirements.
class UniversityRequirementItem {
  final int number;
  final String category;
  final String requirement;
  final String whyNeeded;
  final String collectedVia;
  final String requiredStatus;

  const UniversityRequirementItem({
    required this.number,
    required this.category,
    required this.requirement,
    required this.whyNeeded,
    required this.collectedVia,
    required this.requiredStatus,
  });
}

/// Complete 19-point University Registration Requirements Checklist.
const List<UniversityRequirementItem> kUniversityRegistrationRequirements =
    <UniversityRequirementItem>[
      // University (1 - 5)
      UniversityRequirementItem(
        number: 1,
        category: 'University',
        requirement: 'Full official university name',
        whyNeeded: 'Identifies the institution',
        collectedVia: 'Request form',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 2,
        category: 'University',
        requirement:
            'Institution type (public, private, other) and a recognition reference (HEC recognition or charter/notification number, or an official link)',
        whyNeeded: 'Confirms it is a real, recognized institution',
        collectedVia: 'Request form, verified by support',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 3,
        category: 'University',
        requirement: 'Main campus address, city, and province',
        whyNeeded: 'Locates the campus and spots duplicates',
        collectedVia: 'Request form',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 4,
        category: 'University',
        requirement: 'Official website URL',
        whyNeeded: 'Lets us cross-check the staff directory and email domain',
        collectedVia: 'Request form',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 5,
        category: 'University',
        requirement:
            'Campus to onboard (name) and approximate student count',
        whyNeeded: 'Defines the scope of the registration',
        collectedVia: 'Request form',
        requiredStatus: 'Campus: yes. Student count: optional',
      ),

      // Focal person (6 - 9)
      UniversityRequirementItem(
        number: 6,
        category: 'Focal person',
        requirement: 'Full name',
        whyNeeded: 'Identity of the admin',
        collectedVia: 'Request form',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 7,
        category: 'Focal person',
        requirement:
            "Designation and department (e.g. Registrar's Office, IT Director)",
        whyNeeded: 'Shows they hold a suitable role',
        collectedVia: 'Request form',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 8,
        category: 'Focal person',
        requirement:
            'Official university email (university domain, not Gmail/Yahoo)',
        whyNeeded: 'Domain must match the university website',
        collectedVia: 'Request form',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 9,
        category: 'Focal person',
        requirement:
            'Mobile/WhatsApp number and an official office phone or extension',
        whyNeeded: 'Support contact and callback',
        collectedVia: 'Mobile in form, office number via support',
        requiredStatus: 'Yes',
      ),

      // Authorization (10 - 12)
      UniversityRequirementItem(
        number: 10,
        category: 'Authorization',
        requirement:
            'Authorization letter on university letterhead, signed by the Registrar, Director, or head of department. It must name the focal person and be dated.',
        whyNeeded: 'Proves the person may act for the university',
        collectedVia: 'Emailed to support with the request reference',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 11,
        category: 'Authorization',
        requirement:
            'Name, designation, and official phone of the authorizing officer',
        whyNeeded: 'Lets support call back to confirm',
        collectedVia: 'Request form',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 12,
        category: 'Authorization',
        requirement:
            'Proof of employment: a staff directory link, or the university ID card shown on a short video call (we do not keep a copy)',
        whyNeeded: 'Confirms the person works there',
        collectedVia: 'Support channel',
        requiredStatus: 'Yes (one of the two)',
      ),

      // Agreements (13 - 15)
      UniversityRequirementItem(
        number: 13,
        category: 'Agreements',
        requirement:
            'Accept the Terms of Use and Privacy Policy, and confirm they are authorized to represent the university',
        whyNeeded: 'Legal basis for the account',
        collectedVia: 'Form checkboxes',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 14,
        category: 'Agreements',
        requirement:
            'Agree to the credential rules: keep them private, change the password at first login, use two-step verification, never share the account, and report loss immediately',
        whyNeeded: 'Reduces account takeover risk',
        collectedVia: 'Form checkbox',
        requiredStatus: 'Yes',
      ),
      UniversityRequirementItem(
        number: 15,
        category: 'Agreements',
        requirement:
            'Agree to keep campus information accurate and to tell support when the focal person changes',
        whyNeeded: 'Keeps access current',
        collectedVia: 'Form checkbox',
        requiredStatus: 'Yes',
      ),

      // After approval (onboarding) (16 - 19)
      UniversityRequirementItem(
        number: 16,
        category: 'After approval (onboarding)',
        requirement: 'A backup admin, verified the same way',
        whyNeeded: 'Continuity if the focal person leaves',
        collectedVia: 'Support channel',
        requiredStatus: 'Recommended',
      ),
      UniversityRequirementItem(
        number: 17,
        category: 'After approval (onboarding)',
        requirement:
            'Initial campus structure: building names and sections (Lecture Rooms, Labs, and so on)',
        whyNeeded: 'Speeds up setup',
        collectedVia: 'Admin in app',
        requiredStatus: 'Optional',
      ),
      UniversityRequirementItem(
        number: 18,
        category: 'After approval (onboarding)',
        requirement: 'Logo and a short description',
        whyNeeded: 'Branding',
        collectedVia: 'Admin in app',
        requiredStatus: 'Optional',
      ),
      UniversityRequirementItem(
        number: 19,
        category: 'After approval (onboarding)',
        requirement:
            'A smartphone with GPS and internet for on-site location capture',
        whyNeeded: 'The capture feature needs it',
        collectedVia: 'Info only',
        requiredStatus: 'Heads-up',
      ),
    ];

/// Register Your University Screen (`lib/ui/auth/register_university_screen.dart`).
///
/// Displays:
/// - Header ("Register your university")
/// - Official Support Email Banner (`raastasupport2026@gmail.com`) for sending
///   required documents (Authorization Letter on university letterhead, etc.)
/// - "How it works" 4-step stepper
/// - Complete 19-point Requirements Checklist & User Agreement / Terms & Conditions
/// - Primary CTA "Send a request" -> Request Access Form with mandatory agreement
///   checkboxes (#13, #14, #15), field validation, honeypot, double-submit guard
/// - "Or contact support directly" tiles (Email, WhatsApp, Call) with url_launcher
///   + SnackBar & Clipboard fallback
/// - 4 FAQ expandables
class RegisterUniversityScreen extends StatefulWidget {
  const RegisterUniversityScreen({
    super.key,
    required this.onBackToWelcome,
    required this.onSignInAsAdmin,
    this.supportEmail = kSupportEmail,
    this.supportWhatsApp = kSupportWhatsApp,
    this.supportPhone = kSupportPhone,
    this.supportHoursText = kSupportHoursText,
    this.supportResponseText = kSupportResponseText,
    this.urlLauncherOverride,
    this.initialShowForm = false,
  });

  final VoidCallback onBackToWelcome;
  final VoidCallback onSignInAsAdmin;
  final String supportEmail;
  final String supportWhatsApp;
  final String supportPhone;
  final String supportHoursText;
  final String supportResponseText;
  final Future<bool> Function(Uri uri)? urlLauncherOverride;
  final bool initialShowForm;

  /// Builds the prefilled `mailto:` URI for university registration.
  static Uri buildSupportMailtoUri(String email) {
    final subject = Uri.encodeComponent(
      'University registration request - Campus Navigator',
    );
    final body = Uri.encodeComponent(
      'Hello Campus Navigator support team,\n\n'
      'We would like to register our university and attach our signed Authorization Letter:\n'
      '- Official University Name: \n'
      '- Institution Type & HEC/Charter Ref: \n'
      '- Campus Address, City & Province: \n'
      '- Official Website URL: \n'
      '- Focal Person Full Name: \n'
      '- Designation & Department: \n'
      '- Official Email: \n'
      '- Mobile / Office Phone: \n'
      '- Authorizing Officer Name, Designation & Phone: \n\n'
      'Attached: Signed Authorization Letter on university letterhead.\n\n'
      'Thank you.',
    );
    return Uri.parse('mailto:$email?subject=$subject&body=$body');
  }

  /// Builds the prefilled `https://wa.me/<number>` URI for WhatsApp support.
  static Uri buildSupportWhatsAppUri(String digitsOnlyNumber) {
    final cleanDigits = digitsOnlyNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final text = Uri.encodeComponent(
      'Hello Campus Navigator support team, I would like to register our university for admin access.',
    );
    return Uri.parse('https://wa.me/$cleanDigits?text=$text');
  }

  /// Builds the `tel:` URI for phone support.
  static Uri buildSupportTelUri(String phone) {
    return Uri(scheme: 'tel', path: phone.trim());
  }

  @override
  State<RegisterUniversityScreen> createState() =>
      _RegisterUniversityScreenState();
}

class _RegisterUniversityScreenState extends State<RegisterUniversityScreen> {
  late bool _showRequestForm = widget.initialShowForm;
  String _selectedRequirementCategory = 'All';

  // Request Access Form controllers (preserved on error!)
  final _universityCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _designationCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _messageCtrl = TextEditingController();
  final _honeypotCtrl = TextEditingController();

  // Mandatory User Agreement checkboxes (#13, #14, #15)
  bool _agreeTermsAndAuth = true;
  bool _agreeCredentialRules = true;
  bool _agreeAccuracyAndUpdates = true;

  bool _submitting = false;
  bool _requestSucceeded = false;
  String? _formError;

  @override
  void dispose() {
    _universityCtrl.dispose();
    _nameCtrl.dispose();
    _designationCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _messageCtrl.dispose();
    _honeypotCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchContactUri(
    Uri uri, {
    required String copyFallbackValue,
    required String label,
  }) async {
    bool launched = false;
    try {
      if (widget.urlLauncherOverride != null) {
        launched = await widget.urlLauncherOverride!(uri);
      } else {
        launched = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
      }
    } catch (_) {
      launched = false;
    }

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not open $label ($copyFallbackValue).'),
          action: SnackBarAction(
            label: 'Copy',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: copyFallbackValue));
            },
          ),
        ),
      );
    }
  }

  void _copySupportEmail() {
    final targetEmail = widget.supportEmail.trim();
    if (targetEmail.isEmpty) return;
    Clipboard.setData(ClipboardData(text: targetEmail));
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Support email copied: $targetEmail'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showUserAgreementModal() {
    final targetEmail = widget.supportEmail.trim().isNotEmpty
        ? widget.supportEmail.trim()
        : kSupportEmail;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
          ),
          decoration: const BoxDecoration(
            color: CampusColors.lightSurface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: CampusColors.paleOak,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'University Admin User Agreement & Terms',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: CampusColors.deepNavy,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Required agreements (#13–#15) and document submission policy for university focal persons.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const Divider(height: 22),
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const _AgreementClauseCard(
                          number: '13',
                          title:
                              'Terms of Use, Privacy Policy & Institutional Authorization',
                          body:
                              'You accept the Campus Navigator Terms of Use and Privacy Policy, and confirm that you are officially authorized by your university (Registrar, Director, or Head of Department) to represent and onboard the institution.',
                        ),
                        const SizedBox(height: 10),
                        const _AgreementClauseCard(
                          number: '14',
                          title:
                              'Credential Security, Password Change & Two-Step Verification',
                          body:
                              'You agree to keep issued admin credentials strictly private, change your temporary password immediately at first login, enable two-step verification (TOTP MFA), never share the account, and report any suspected credential loss immediately to the support team.',
                        ),
                        const SizedBox(height: 10),
                        const _AgreementClauseCard(
                          number: '15',
                          title:
                              'Campus Data Accuracy & Focal Person Transition Notice',
                          body:
                              'You agree to keep all campus sections, locations, and navigation routes accurate, and to notify our support team promptly whenever the designated university focal person changes so access can be updated or revoked.',
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: CampusColors.deepNavy.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color:
                                  CampusColors.deepNavy.withValues(alpha: 0.18),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              const Text(
                                'Document Submission Email',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: CampusColors.deepNavy,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Send your signed Authorization Letter on university letterhead (#10) and supporting verification documents to:\n$targetEmail',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: CampusColors.spaceIndigo,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                AuthGradientPillButton(
                  label: 'I Understand & Agree',
                  role: UserRole.admin,
                  onPressed: () {
                    setState(() {
                      _agreeTermsAndAuth = true;
                      _agreeCredentialRules = true;
                      _agreeAccuracyAndUpdates = true;
                    });
                    Navigator.of(ctx).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _submitRequestForm() async {
    if (_submitting) return; // Double-submit guard

    final uni = _universityCtrl.text.trim();
    final name = _nameCtrl.text.trim();
    final desig = _designationCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final msg = _messageCtrl.text.trim();
    final honeypot = _honeypotCtrl.text;

    if (uni.length < 2 || uni.length > 120) {
      setState(() {
        _formError = 'University name must be between 2 and 120 characters.';
      });
      return;
    }
    if (name.length < 2 || name.length > 80) {
      setState(() {
        _formError = 'Full name must be between 2 and 80 characters.';
      });
      return;
    }
    if (desig.length < 2 || desig.length > 80) {
      setState(() {
        _formError = 'Designation must be between 2 and 80 characters.';
      });
      return;
    }
    final emailErr = AuthController.validateEmail(email);
    if (emailErr != null) {
      setState(() => _formError = emailErr);
      return;
    }
    final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone.length < 7 ||
        phone.length > 20 ||
        !RegExp(r'^[+0-9 ()-]+$').hasMatch(phone) ||
        digits.length < 7 ||
        digits.length > 15) {
      setState(() {
        _formError = 'Please enter a valid phone number (7–20 digits).';
      });
      return;
    }
    if (msg.length > 500) {
      setState(() {
        _formError = 'Message cannot exceed 500 characters.';
      });
      return;
    }

    if (!_agreeTermsAndAuth ||
        !_agreeCredentialRules ||
        !_agreeAccuracyAndUpdates) {
      setState(() {
        _formError =
            'Please accept all three University Admin Agreements (#13, #14, and #15) to submit your request.';
      });
      return;
    }

    setState(() {
      _submitting = true;
      _formError = null;
    });

    try {
      final auth = context.read<AuthController>();
      final err = await auth.submitAdminAccessRequest(
        university: uni,
        name: name,
        designation: desig,
        email: email,
        phone: phone,
        message: msg,
        honeypot: honeypot,
      );
      if (!mounted) return;
      if (err != null) {
        setState(() {
          _formError = err;
        });
      } else {
        setState(() {
          _requestSucceeded = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasEmail = widget.supportEmail.trim().isNotEmpty;
    final hasWhatsApp = widget.supportWhatsApp.trim().isNotEmpty;
    final hasPhone = widget.supportPhone.trim().isNotEmpty;
    final displayEmail =
        hasEmail ? widget.supportEmail.trim() : kSupportEmail;

    return Scaffold(
      backgroundColor: CampusColors.lightSurface,
      body: PastelWaveBackdrop(
        role: UserRole.admin,
        waveHeightFraction: 0.28,
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                children: <Widget>[
                  // Top Bar
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 16, 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        TextButton.icon(
                          key: const Key('register_uni_back_btn'),
                          onPressed: widget.onBackToWelcome,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(76, 48),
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
                        const Flexible(
                          child: RoleBadgeChip(
                            role: UserRole.admin,
                            frosted: true,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Scrollable Sheet Content
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: CampusColors.lightSurface,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: CampusColors.ambientShadow(0.12),
                            blurRadius: 24,
                            offset: const Offset(0, -6),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(28),
                        ),
                        child: SingleChildScrollView(
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.fromLTRB(
                            20,
                            22,
                            20,
                            28 + MediaQuery.paddingOf(context).bottom,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              // 1. Header with icon, title, subtitle
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: CampusColors.deepNavy,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: const Icon(
                                      Icons.account_balance_rounded,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          'Register your university',
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineMedium
                                              ?.copyWith(fontSize: 22),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Admin accounts are created by our support team so that only verified university representatives get access.',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // 2. Official Support Email Banner for sending required documents
                              Container(
                                key: const Key('official_support_email_banner'),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: CampusColors.deepNavy
                                      .withValues(alpha: 0.06),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: CampusColors.deepNavy
                                        .withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    const Row(
                                      children: <Widget>[
                                        Icon(
                                          Icons.verified_user_rounded,
                                          size: 18,
                                          color: CampusColors.deepNavy,
                                        ),
                                        SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Send Required Verification Documents To:',
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                              color: CampusColors.deepNavy,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    SelectableText(
                                      displayEmail,
                                      key: const Key('support_email_text'),
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w800,
                                        color: CampusColors.amethyst,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Email your signed Authorization Letter on university letterhead (#10) and verification details to our support team at the address above.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        height: 1.35,
                                        color: CampusColors.spaceIndigo,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: <Widget>[
                                        OutlinedButton.icon(
                                          key: const Key(
                                            'copy_support_email_btn',
                                          ),
                                          onPressed: _copySupportEmail,
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(110, 40),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            foregroundColor:
                                                CampusColors.deepNavy,
                                            side: const BorderSide(
                                              color: CampusColors.deepNavy,
                                            ),
                                            shape: const StadiumBorder(),
                                          ),
                                          icon: const Icon(
                                            Icons.copy_rounded,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            'Copy Email',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        OutlinedButton.icon(
                                          key: const Key(
                                            'view_user_agreement_btn',
                                          ),
                                          onPressed: _showUserAgreementModal,
                                          style: OutlinedButton.styleFrom(
                                            minimumSize: const Size(130, 40),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 6,
                                            ),
                                            foregroundColor:
                                                CampusColors.amethyst,
                                            side: const BorderSide(
                                              color: CampusColors.amethyst,
                                            ),
                                            shape: const StadiumBorder(),
                                          ),
                                          icon: const Icon(
                                            Icons.gavel_rounded,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            'User Agreement & Terms',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),

                              // 3. "How it works" 4-step stepper
                              const Text(
                                'How it works',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: CampusColors.spaceIndigo,
                                ),
                              ),
                              const SizedBox(height: 10),
                              const _HowItWorksStepper(),
                              const SizedBox(height: 18),

                              // 4. Complete 19-Point Requirements Checklist
                              _buildRequirementsChecklistSection(context),
                              const SizedBox(height: 18),

                              // 5. Primary button "Send a request" or Request Access Form
                              if (!_showRequestForm)
                                AuthGradientPillButton(
                                  key: const Key('register_uni_open_form_btn'),
                                  label: 'Send a request',
                                  role: UserRole.admin,
                                  onPressed: () {
                                    setState(() => _showRequestForm = true);
                                  },
                                )
                              else
                                _buildRequestAccessForm(context, displayEmail),

                              const SizedBox(height: 22),

                              // 6. "Or contact support directly" (Email, WhatsApp, Call)
                              if (hasEmail ||
                                  hasWhatsApp ||
                                  hasPhone) ...<Widget>[
                                const Text(
                                  'Or contact support directly',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: CampusColors.spaceIndigo,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                if (hasEmail) ...<Widget>[
                                  _SupportContactTile(
                                    key: const Key('support_tile_email'),
                                    icon: Icons.mail_outline_rounded,
                                    title: 'Email',
                                    subtitle: widget.supportEmail.trim(),
                                    accentColor: CampusColors.amethyst,
                                    onTap: () => _launchContactUri(
                                      RegisterUniversityScreen
                                          .buildSupportMailtoUri(
                                            widget.supportEmail.trim(),
                                          ),
                                      copyFallbackValue:
                                          widget.supportEmail.trim(),
                                      label: 'Email',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                if (hasWhatsApp) ...<Widget>[
                                  _SupportContactTile(
                                    key: const Key('support_tile_whatsapp'),
                                    icon: Icons.chat_bubble_outline_rounded,
                                    title: 'WhatsApp',
                                    subtitle:
                                        '+${widget.supportWhatsApp.trim().replaceAll(RegExp(r'[^0-9]'), '')}',
                                    accentColor: CampusColors.success,
                                    onTap: () => _launchContactUri(
                                      RegisterUniversityScreen
                                          .buildSupportWhatsAppUri(
                                            widget.supportWhatsApp.trim(),
                                          ),
                                      copyFallbackValue:
                                          widget.supportWhatsApp.trim(),
                                      label: 'WhatsApp',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                if (hasPhone) ...<Widget>[
                                  _SupportContactTile(
                                    key: const Key('support_tile_call'),
                                    icon: Icons.call_outlined,
                                    title: 'Call',
                                    subtitle: widget.supportPhone.trim(),
                                    accentColor: CampusColors.deepNavy,
                                    onTap: () => _launchContactUri(
                                      RegisterUniversityScreen
                                          .buildSupportTelUri(
                                            widget.supportPhone.trim(),
                                          ),
                                      copyFallbackValue:
                                          widget.supportPhone.trim(),
                                      label: 'Phone',
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                              ],

                              if (widget.supportHoursText.trim().isNotEmpty ||
                                  widget.supportResponseText
                                      .trim()
                                      .isNotEmpty) ...<Widget>[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: CampusColors.lavenderVeil
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      if (widget.supportHoursText
                                          .trim()
                                          .isNotEmpty)
                                        Text(
                                          widget.supportHoursText.trim(),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: CampusColors.spaceIndigo,
                                          ),
                                        ),
                                      if (widget.supportResponseText
                                          .trim()
                                          .isNotEmpty) ...<Widget>[
                                        const SizedBox(height: 2),
                                        Text(
                                          widget.supportResponseText.trim(),
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: CampusColors.blueSlate,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 22),
                              ],

                              // 7. FAQ Expandables
                              const Text(
                                'Frequently Asked Questions',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: CampusColors.spaceIndigo,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _buildFaqTile(
                                title: "Why can't I sign up as an admin?",
                                body:
                                    'To protect campus data, admin accounts are verified and issued by our support team.',
                              ),
                              _buildFaqTile(
                                title: 'What will you ask me for?',
                                body:
                                    'Your university details, focal person name, designation, official university email, and a signed authorization letter on university letterhead sent to $displayEmail; we also call back the authorizing officer to confirm.',
                              ),
                              _buildFaqTile(
                                title: 'I already have admin credentials',
                                body:
                                    'Use your provisioned official email and password on the Sign in screen with the Admin tab selected.',
                                actionButton: TextButton.icon(
                                  key: const Key('faq_signin_admin_btn'),
                                  onPressed: widget.onSignInAsAdmin,
                                  icon: const Icon(
                                    Icons.login_rounded,
                                    size: 17,
                                  ),
                                  label: const Text(
                                    'Sign in with Admin selected',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                              _buildFaqTile(
                                title:
                                    'Can students register their university?',
                                body:
                                    'Only an authorized university representative can request admin access.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRequirementsChecklistSection(BuildContext context) {
    const categories = <String>[
      'All',
      'University',
      'Focal person',
      'Authorization',
      'Agreements',
      'After approval (onboarding)',
    ];

    final filtered = _selectedRequirementCategory == 'All'
        ? kUniversityRegistrationRequirements
        : kUniversityRegistrationRequirements
            .where((r) => r.category == _selectedRequirementCategory)
            .toList();

    return Container(
      key: const Key('university_requirements_section'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: CampusColors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: CampusColors.paleOak),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(
                Icons.fact_check_outlined,
                color: CampusColors.deepNavy,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Registration Requirements Checklist (19 Items)',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: CampusColors.spaceIndigo,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Review the required university details, focal person verification, authorization letter, and user agreements below.',
            style: TextStyle(
              fontSize: 12,
              color: CampusColors.blueSlate,
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: categories.map((cat) {
                final active = _selectedRequirementCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(
                      cat,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight:
                            active ? FontWeight.w700 : FontWeight.w500,
                        color: active ? Colors.white : CampusColors.spaceIndigo,
                      ),
                    ),
                    selected: active,
                    selectedColor: CampusColors.deepNavy,
                    backgroundColor:
                        CampusColors.lavenderVeil.withValues(alpha: 0.45),
                    onSelected: (_) {
                      setState(() => _selectedRequirementCategory = cat);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          ...filtered.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: CampusColors.lightSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: CampusColors.paleOak.withValues(alpha: 0.7),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: CampusColors.deepNavy,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            '#${item.number} · ${item.category}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: item.requiredStatus.startsWith('Yes') ||
                                    item.requiredStatus.startsWith('Campus: yes')
                                ? CampusColors.amethyst.withValues(alpha: 0.14)
                                : CampusColors.paleOak.withValues(alpha: 0.40),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            'Required: ${item.requiredStatus}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: CampusColors.spaceIndigo,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.requirement,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: CampusColors.spaceIndigo,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Why we need it: ${item.whyNeeded} · Collected via: ${item.collectedVia}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: CampusColors.blueSlate,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRequestAccessForm(BuildContext context, String displayEmail) {
    if (_requestSucceeded) {
      return Container(
        key: const Key('request_access_success_card'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: CampusColors.successSoftBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: CampusColors.success.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Icon(
              Icons.check_circle_outline_rounded,
              color: CampusColors.success,
              size: 44,
            ),
            const SizedBox(height: 10),
            const Text(
              'Request received. Our support team will contact you using the details you provided.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w700,
                color: CampusColors.spaceIndigo,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Next step: Please email your signed Authorization Letter on university letterhead (#10) to $displayEmail.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: CampusColors.blueSlate,
              ),
            ),
            const SizedBox(height: 16),
            AuthGradientPillButton(
              key: const Key('request_success_back_welcome_btn'),
              label: 'Back to Welcome',
              role: UserRole.admin,
              onPressed: widget.onBackToWelcome,
            ),
          ],
        ),
      );
    }

    return Container(
      key: const Key('request_access_form_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: CampusColors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: CampusColors.paleOak),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const Text(
            'University Admin Access Request',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: CampusColors.spaceIndigo,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Fill in the details below and email your signed Authorization Letter (#10) to $displayEmail.',
            style: const TextStyle(
              fontSize: 12,
              color: CampusColors.blueSlate,
            ),
          ),
          const SizedBox(height: 14),
          LabeledInputField(
            fieldKey: const Key('req_university_field'),
            label: 'University name',
            hintText: 'e.g. FAST-NUCES Islamabad Campus (HEC Recognized)',
            icon: Icons.account_balance_outlined,
            controller: _universityCtrl,
            accentColor: CampusColors.deepNavy,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() => _formError = null),
          ),
          const SizedBox(height: 12),
          LabeledInputField(
            fieldKey: const Key('req_name_field'),
            label: 'Your full name',
            hintText: 'Dr. Kamran Siddiqui',
            icon: Icons.person_outline_rounded,
            controller: _nameCtrl,
            accentColor: CampusColors.deepNavy,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.name],
            onChanged: (_) => setState(() => _formError = null),
          ),
          const SizedBox(height: 12),
          LabeledInputField(
            fieldKey: const Key('req_designation_field'),
            label: 'Designation & department',
            hintText: "e.g. Registrar's Office / IT Director",
            icon: Icons.badge_outlined,
            controller: _designationCtrl,
            accentColor: CampusColors.deepNavy,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() => _formError = null),
          ),
          const SizedBox(height: 12),
          LabeledInputField(
            fieldKey: const Key('req_email_field'),
            label: 'Official email',
            hintText: 'focal.person@university.edu.pk',
            icon: Icons.mail_outline_rounded,
            controller: _emailCtrl,
            accentColor: CampusColors.deepNavy,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.email],
            onChanged: (_) => setState(() => _formError = null),
          ),
          const SizedBox(height: 12),
          LabeledInputField(
            fieldKey: const Key('req_phone_field'),
            label: 'Mobile / Official phone',
            hintText: '+92 300 1234567',
            icon: Icons.phone_outlined,
            controller: _phoneCtrl,
            accentColor: CampusColors.deepNavy,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.next,
            autofillHints: const <String>[AutofillHints.telephoneNumber],
            onChanged: (_) => setState(() => _formError = null),
          ),
          const SizedBox(height: 12),
          LabeledInputField(
            fieldKey: const Key('req_message_field'),
            label:
                'Institution details, website URL & authorizing officer (optional)',
            hintText:
                'Include campus city/province, website URL, HEC ref, and authorizing officer name/phone',
            icon: Icons.notes_rounded,
            controller: _messageCtrl,
            accentColor: CampusColors.deepNavy,
            maxLines: 3,
            maxLength: 500,
            textInputAction: TextInputAction.done,
            onChanged: (_) => setState(() => _formError = null),
          ),

          // Hidden honeypot field (must stay empty; hidden from real users)
          Offstage(
            offstage: true,
            child: TextField(
              key: const Key('req_honeypot_field'),
              controller: _honeypotCtrl,
              decoration: const InputDecoration(
                labelText: 'Leave this field empty',
              ),
            ),
          ),

          const SizedBox(height: 6),
          // Mandatory Agreement Checkboxes (#13, #14, #15)
          const Text(
            'Mandatory User Agreements (#13–#15)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: CampusColors.deepNavy,
            ),
          ),
          const SizedBox(height: 6),
          _AgreementCheckboxTile(
            checkboxKey: const Key('agree_terms_auth_checkbox'),
            value: _agreeTermsAndAuth,
            onChanged: (v) => setState(() => _agreeTermsAndAuth = v),
            text:
                '#13 I accept the Terms of Use and Privacy Policy, and confirm I am authorized to represent the university.',
          ),
          _AgreementCheckboxTile(
            checkboxKey: const Key('agree_credential_rules_checkbox'),
            value: _agreeCredentialRules,
            onChanged: (v) => setState(() => _agreeCredentialRules = v),
            text:
                '#14 I agree to keep credentials private, change the password at first login, use two-step verification, never share the account, and report loss immediately.',
          ),
          _AgreementCheckboxTile(
            checkboxKey: const Key('agree_accuracy_updates_checkbox'),
            value: _agreeAccuracyAndUpdates,
            onChanged: (v) => setState(() => _agreeAccuracyAndUpdates = v),
            text:
                '#15 I agree to keep campus information accurate and inform support when the focal person changes.',
          ),

          if (_formError != null && _formError!.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              key: const Key('request_access_error_banner'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: CampusColors.error,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _formError!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const Key('request_access_retry_btn'),
                      onPressed: _submitting ? null : _submitRequestForm,
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        minimumSize: const Size(64, 36),
                      ),
                      child: const Text(
                        'Retry',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          AuthGradientPillButton(
            key: const Key('req_submit_btn'),
            label: 'Submit request',
            loadingLabel: 'Submitting request…',
            role: UserRole.admin,
            loading: _submitting,
            onPressed: _submitRequestForm,
          ),
        ],
      ),
    );
  }

  Widget _buildFaqTile({
    required String title,
    required String body,
    Widget? actionButton,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: CampusColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CampusColors.paleOak),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: CampusColors.spaceIndigo,
          ),
        ),
        children: <Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              body,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: CampusColors.blueSlate,
              ),
            ),
          ),
          if (actionButton != null) ...<Widget>[
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerLeft, child: actionButton),
          ],
        ],
      ),
    );
  }
}

class _HowItWorksStepper extends StatelessWidget {
  const _HowItWorksStepper();

  @override
  Widget build(BuildContext context) {
    const steps = <({IconData icon, String title, String subtitle})>[
      (
        icon: Icons.send_outlined,
        title: '1. Send us a request',
        subtitle:
            'Submit the request form and email your signed authorization letter.',
      ),
      (
        icon: Icons.verified_outlined,
        title: '2. We verify your university contact',
        subtitle:
            'Our support team confirms your official domain and calls the authorizing officer.',
      ),
      (
        icon: Icons.vpn_key_outlined,
        title: '3. You receive your admin credentials',
        subtitle:
            'Credentials are issued out-of-band across two separate channels.',
      ),
      (
        icon: Icons.lock_reset_rounded,
        title: '4. Sign in as Admin and set a new password',
        subtitle:
            'Log in on the Admin tab, change your temporary password, and start managing your campus.',
      ),
    ];

    return Column(
      children: steps
          .map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: CampusColors.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: CampusColors.paleOak.withValues(alpha: 0.75),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: CampusColors.deepNavy.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        s.icon,
                        size: 18,
                        color: CampusColors.deepNavy,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            s.title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: CampusColors.spaceIndigo,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            s.subtitle,
                            style: const TextStyle(
                              fontSize: 12,
                              color: CampusColors.blueSlate,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _SupportContactTile extends StatelessWidget {
  const _SupportContactTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title support: $subtitle',
      child: Material(
        color: CampusColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: CampusColors.paleOak),
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: accentColor, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: CampusColors.spaceIndigo,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: CampusColors.blueSlate,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.open_in_new_rounded,
                    size: 18,
                    color: accentColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AgreementCheckboxTile extends StatelessWidget {
  const _AgreementCheckboxTile({
    required this.checkboxKey,
    required this.value,
    required this.onChanged,
    required this.text,
  });

  final Key checkboxKey;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String text;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: checkboxKey,
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: 24,
                height: 24,
                child: Checkbox(
                  value: value,
                  onChanged: (v) => onChanged(v ?? false),
                  activeColor: CampusColors.deepNavy,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: CampusColors.spaceIndigo,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AgreementClauseCard extends StatelessWidget {
  const _AgreementClauseCard({
    required this.number,
    required this.title,
    required this.body,
  });

  final String number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: CampusColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: CampusColors.paleOak),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Agreement #$number — $title',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: CampusColors.deepNavy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: const TextStyle(
              fontSize: 12,
              height: 1.4,
              color: CampusColors.spaceIndigo,
            ),
          ),
        ],
      ),
    );
  }
}
