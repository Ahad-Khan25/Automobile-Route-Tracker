import 'package:flutter/material.dart';

import '../../core/constants.dart';
import '../intro/widgets/campus_explorer_illustration.dart';
import '../intro/widgets/pastel_wave_backdrop.dart';
import '../theme/campus_theme.dart';

/// Welcome screen (`lib/ui/auth/welcome_screen.dart`) shown on every signed-out
/// start and after sign-out.
///
/// Features:
/// - App logo (`CampusLogoBadge`) + name + one-line tagline
/// - Teammate 2's animated `CampusExplorerIllustration`
/// - Primary button "Sign in"
/// - Secondary button "Create account"
/// - Optional "Continue as visitor" text button
/// - Visually distinct, calm info card at the bottom:
///   "Want to register your university? Contact our support team" -> opens
///   `RegisterUniversityScreen`.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    super.key,
    required this.onSignIn,
    required this.onCreateAccount,
    required this.onRegisterUniversity,
    this.onContinueAsVisitor,
    this.maxHeight,
  });

  final VoidCallback onSignIn;
  final VoidCallback onCreateAccount;
  final VoidCallback onRegisterUniversity;
  final VoidCallback? onContinueAsVisitor;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final availH = maxHeight ?? constraints.maxHeight;
          final compact = availH < 680;
          final illustrationSize = (availH * 0.28).clamp(96.0, 250.0);

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: compact ? 10 : 20,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (availH - (compact ? 24 : 40)).clamp(0.0, 1200.0),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // 1. App Logo + Name + One-line tagline
                  Column(
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const CampusLogoBadge(size: 46, borderRadius: 14),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              kAppName,
                              key: const Key('welcome_app_name'),
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: CampusColors.spaceIndigo,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: compact ? 8 : 12),
                      Text(
                        'Welcome',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .displaySmall
                            ?.copyWith(fontSize: compact ? 26 : 32),
                      ),
                      const SizedBox(height: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 330),
                        child: Text(
                          'Live university bus tracking, stop-by-stop ETAs & missed-bus catch-up helper.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyMedium
                              ?.copyWith(
                                color: CampusColors.spaceIndigo.withValues(
                                  alpha: 0.86,
                                ),
                              ),
                        ),
                      ),
                    ],
                  ),

                  // 2. Teammate 2 animated student navigator illustration
                  Padding(
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 4 : 10,
                    ),
                    child: Center(
                      child: CampusExplorerIllustration(
                        size: illustrationSize,
                      ),
                    ),
                  ),

                  // 3. Primary "Sign in", Secondary "Create account", Visitor CTA,
                  //    and "Want to register your university?" card
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      ElevatedButton(
                        key: const Key('welcome_login_btn'),
                        onPressed: onSignIn,
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 52),
                          backgroundColor: CampusColors.spaceIndigo,
                          foregroundColor: Colors.white,
                          elevation: 6,
                          shadowColor: CampusColors.ambientShadow(0.18),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'Sign in',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        key: const Key('welcome_create_account_btn'),
                        onPressed: onCreateAccount,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 52),
                          backgroundColor:
                              CampusColors.surfaceCard.withValues(alpha: 0.88),
                          foregroundColor: CampusColors.amethyst,
                          side: const BorderSide(
                            color: CampusColors.amethyst,
                            width: 1.6,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'Create account',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (onContinueAsVisitor != null) ...<Widget>[
                        const SizedBox(height: 4),
                        Center(
                          child: TextButton.icon(
                            key: const Key('welcome_visitor_btn'),
                            onPressed: onContinueAsVisitor,
                            style: TextButton.styleFrom(
                              minimumSize: const Size(120, 48),
                              foregroundColor: CampusColors.spaceIndigo,
                            ),
                            icon: const Icon(
                              Icons.explore_outlined,
                              size: 18,
                            ),
                            label: const Text(
                              'Continue as visitor',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      // Visually distinct, calm info card at bottom:
                      // "Want to register your university? Contact our support team"
                      Semantics(
                        button: true,
                        label:
                            'Want to register your university? Contact our support team',
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            key: const Key('welcome_register_university_card'),
                            onTap: onRegisterUniversity,
                            borderRadius: BorderRadius.circular(18),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 58),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: CampusColors.deepNavy
                                        .withValues(alpha: 0.22),
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: CampusColors.deepNavy
                                            .withValues(alpha: 0.10),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(
                                        Icons.account_balance_rounded,
                                        color: CampusColors.deepNavy,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Want to register your university?',
                                            style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w700,
                                              color: CampusColors.deepNavy,
                                            ),
                                          ),
                                          SizedBox(height: 2),
                                          Text(
                                            'Contact our support team',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: CampusColors.blueSlate,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: CampusColors.deepNavy,
                                      size: 22,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
