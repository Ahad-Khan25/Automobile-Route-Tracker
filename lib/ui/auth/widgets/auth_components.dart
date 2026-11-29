import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../data/models.dart';
import '../../theme/campus_theme.dart';

/// Smooth sliding 3-way segmented role selector (`Student` | `Driver` | `Admin`)
/// for UniBus sign-in:
/// - "Student" (subtitle: "Phone + OTP", also exposes legacy key `role_tab_user`)
/// - "Driver" (subtitle: "Bus driver ID")
/// - "Admin" (subtitle: "University admin")
class RoleSelectorPill extends StatelessWidget {
  const RoleSelectorPill({
    super.key,
    required this.selectedRole,
    required this.onChanged,
  });

  final UserRole selectedRole;
  final ValueChanged<UserRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    final align = switch (selectedRole) {
      UserRole.user => Alignment.centerLeft,
      UserRole.driver => Alignment.center,
      UserRole.admin => Alignment.centerRight,
    };

    return Container(
      constraints: const BoxConstraints(minHeight: 58),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: CampusColors.lavenderVeil.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: CampusColors.paleOak.withValues(alpha: 0.65),
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / 3;
          return Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: AnimatedAlign(
                  duration: duration,
                  curve: CampusMotion.enterCurve,
                  alignment: align,
                  child: Container(
                    width: segmentWidth,
                    height: double.infinity,
                    decoration: BoxDecoration(
                      gradient:
                          CampusColors.primaryButtonGradient(selectedRole),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: CampusColors.ambientShadow(0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _RoleTab(
                      key: const Key('role_tab_user'),
                      label: 'Student',
                      subtitle: 'Phone + OTP',
                      icon: Icons.school_outlined,
                      active: selectedRole == UserRole.user,
                      onTap: () => onChanged(UserRole.user),
                    ),
                  ),
                  Expanded(
                    child: _RoleTab(
                      key: const Key('role_tab_driver'),
                      label: 'Driver',
                      subtitle: 'Login ID',
                      icon: Icons.directions_bus_filled_outlined,
                      active: selectedRole == UserRole.driver,
                      onTap: () => onChanged(UserRole.driver),
                    ),
                  ),
                  Expanded(
                    child: _RoleTab(
                      key: const Key('role_tab_admin'),
                      label: 'Admin',
                      subtitle: 'Focal person',
                      icon: Icons.admin_panel_settings_outlined,
                      active: selectedRole == UserRole.admin,
                      onTap: () => onChanged(UserRole.admin),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RoleTab extends StatelessWidget {
  const _RoleTab({
    super.key,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final String subtitle;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.white : CampusColors.spaceIndigo;
    final subColor = active
        ? Colors.white.withValues(alpha: 0.88)
        : CampusColors.blueSlate;

    return Semantics(
      button: true,
      selected: active,
      label: '$label ($subtitle)',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(icon, size: 16, color: color),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight:
                              active ? FontWeight.w700 : FontWeight.w600,
                          color: color,
                        ),
                      ),
                    ),
                  ],
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                    color: subColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Official labeled input field matching `03_log_in` / `04_sign_up` / `05_reset_password`.
class LabeledInputField extends StatelessWidget {
  const LabeledInputField({
    super.key,
    required this.label,
    required this.hintText,
    required this.icon,
    required this.controller,
    this.fieldKey,
    this.accentColor = CampusColors.amethyst,
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.autofillHints,
    this.obscureText = false,
    this.suffixIcon,
    this.helperText,
    this.maxLines = 1,
    this.maxLength,
    this.onChanged,
    this.onSubmitted,
  });

  final String label;
  final String hintText;
  final IconData icon;
  final TextEditingController controller;
  final Key? fieldKey;
  final Color accentColor;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? helperText;
  final int maxLines;
  final int? maxLength;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: CampusColors.spaceIndigo,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: 6),
        TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          obscureText: obscureText,
          maxLines: obscureText ? 1 : maxLines,
          maxLength: maxLength,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          style: const TextStyle(
            fontSize: 14.5,
            color: CampusColors.spaceIndigo,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: Icon(icon, size: 20, color: CampusColors.blueSlate),
            suffixIcon: suffixIcon,
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: accentColor, width: 1.75),
            ),
          ),
        ),
        if (helperText != null) ...<Widget>[
          const SizedBox(height: 5),
          Text(
            helperText!,
            style: const TextStyle(
              fontSize: 12,
              color: CampusColors.blueSlate,
            ),
          ),
        ],
      ],
    );
  }
}

/// Official primary gradient pill button (`Amethyst -> Space Indigo` or
/// `Amethyst -> Deep Navy` for Admin) with smooth press feedback & loading state.
class AuthGradientPillButton extends StatefulWidget {
  const AuthGradientPillButton({
    super.key,
    required this.label,
    required this.role,
    required this.onPressed,
    this.loading = false,
    this.loadingLabel = 'Signing in…',
  });

  final String label;
  final UserRole role;
  final VoidCallback? onPressed;
  final bool loading;
  final String loadingLabel;

  @override
  State<AuthGradientPillButton> createState() => _AuthGradientPillButtonState();
}

class _AuthGradientPillButtonState extends State<AuthGradientPillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null || widget.loading;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? 0.98 : 1.0,
        duration: CampusMotion.stateChange,
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration:
              reduceMotion ? Duration.zero : CampusMotion.surfaceEnter,
          curve: CampusMotion.enterCurve,
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 52),
          decoration: BoxDecoration(
            gradient: CampusColors.primaryButtonGradient(widget.role),
            borderRadius: BorderRadius.circular(999),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: CampusColors.ambientShadow(disabled ? 0.08 : 0.18),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: disabled ? null : widget.onPressed,
              borderRadius: BorderRadius.circular(999),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Center(
                  child: widget.loading
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            const SizedBox(
                              width: 19,
                              height: 19,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.3,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Flexible(
                              child: Text(
                                widget.loadingLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Text(
                          widget.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.1,
                          ),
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

/// Clean Google OAuth pill button wired to `AuthController.signInWithGoogle()`
/// matching the official white card pill with Pale Oak outline.
class GoogleAuthButton extends StatelessWidget {
  const GoogleAuthButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: CampusColors.ambientShadow(0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: OutlinedButton(
        onPressed: loading ? null : onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          backgroundColor: CampusColors.surfaceCard,
          foregroundColor: CampusColors.spaceIndigo,
          side: const BorderSide(color: CampusColors.paleOak, width: 1.15),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const SizedBox(
              width: 20,
              height: 20,
              child: CustomPaint(painter: _GoogleLogoPainter()),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: CampusColors.spaceIndigo,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.41;
    final stroke = size.width * 0.18;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    paint.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.55, 1.95, false, paint);

    paint.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.35, 1.38, false, paint);

    paint.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.72, 1.65, false, paint);

    paint.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.82, false, paint);

    final barPaint = Paint()
      ..color = const Color(0xFF4285F4)
      ..strokeWidth = stroke * 0.92
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(center.dx + stroke * 0.1, center.dy),
      Offset(center.dx + radius + stroke * 0.28, center.dy),
      barPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Subtle horizontal micro-shake when an error appears.
class ShakeOnTrigger extends StatefulWidget {
  const ShakeOnTrigger({
    super.key,
    required this.trigger,
    required this.child,
  });

  final int trigger;
  final Widget child;

  @override
  State<ShakeOnTrigger> createState() => _ShakeOnTriggerState();
}

class _ShakeOnTriggerState extends State<ShakeOnTrigger>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  @override
  void didUpdateWidget(covariant ShakeOnTrigger oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final decay = 1.0 - _controller.value;
        final dx = math.sin(_controller.value * math.pi * 6) * 6.5 * decay;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: widget.child,
    );
  }
}

/// Compact 3-segment animated password strength indicator for Sign Up & Password Change.
class PasswordStrengthBar extends StatelessWidget {
  const PasswordStrengthBar({
    super.key,
    required this.password,
  });

  final String password;

  int get _level {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 8 && RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) ||
        RegExp(r'[^a-zA-Z0-9]').hasMatch(password)) {
      score++;
    }
    return score.clamp(1, 3);
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();

    final level = _level;
    final (label, color) = switch (level) {
      1 => ('Weak', CampusColors.error),
      2 => ('Good', CampusColors.amethyst),
      _ => ('Strong', CampusColors.success),
    };

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: <Widget>[
          for (var i = 1; i <= 3; i++)
            Expanded(
              child: AnimatedContainer(
                duration: CampusMotion.stateChange,
                height: 4,
                margin: EdgeInsets.only(right: i < 3 ? 6 : 10),
                decoration: BoxDecoration(
                  color: i <= level
                      ? color
                      : CampusColors.paleOak.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Official Role badge pill: Deep Navy (#0B1D51) solid badge for Admin,
/// airy Lavender Veil / white chip for User.
class RoleBadgeChip extends StatelessWidget {
  const RoleBadgeChip({
    super.key,
    required this.role,
    this.frosted = false,
  });

  final UserRole role;
  final bool frosted;

  @override
  Widget build(BuildContext context) {
    final isAdmin = role == UserRole.admin;
    final bg = isAdmin
        ? CampusColors.deepNavy
        : (frosted
            ? Colors.white.withValues(alpha: 0.68)
            : CampusColors.lavenderVeil);
    final fg = isAdmin ? Colors.white : CampusColors.spaceIndigo;

    return AnimatedContainer(
      duration: CampusMotion.stateChange,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isAdmin
              ? CampusColors.deepNavy
              : Colors.white.withValues(alpha: 0.8),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            isAdmin
                ? Icons.verified_user_outlined
                : (role == UserRole.driver
                    ? Icons.directions_bus_filled_outlined
                    : Icons.school_outlined),
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              isAdmin
                  ? 'Admin'
                  : (role == UserRole.driver ? 'Driver' : 'Student'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
