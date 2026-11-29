import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../data/models.dart';

/// Exact color tokens from `campus_navigator_design_system.md`.
class CampusColors {
  CampusColors._();

  static const Color amethyst = Color(0xFF9055A2);
  static const Color onAmethyst = Color(0xFFFFFFFF);
  static const Color spaceIndigo = Color(0xFF2E294E);
  static const Color onSpaceIndigo = Color(0xFFFFFFFF);
  static const Color prussianBlue = Color(0xFF011638);
  static const Color onPrussianBlue = Color(0xFFFFFFFF);
  static const Color deepNavy = Color(0xFF0B1D51);
  static const Color onDeepNavy = Color(0xFFFFFFFF);
  static const Color lilac = Color(0xFFD499B9);
  static const Color onLilac = Color(0xFF2E294E);
  static const Color cottonRose = Color(0xFFE8C1C5);
  static const Color onCottonRose = Color(0xFF2E294E);
  static const Color lavenderVeil = Color(0xFFE3D8F1);
  static const Color onLavenderVeil = Color(0xFF2E294E);
  static const Color paleOak = Color(0xFFD1C6AD);
  static const Color khakiBeige = Color(0xFFBBADA0);
  static const Color lavenderGrey = Color(0xFF797596);
  static const Color blueSlate = Color(0xFF5D5F71);
  static const Color camel = Color(0xFFAD8A64);
  static const Color onCamel = Color(0xFF2A2A2A);
  static const Color dustyMauve = Color(0xFFA1869E);
  static const Color rosyTaupe = Color(0xFFBF8B85);
  static const Color success = Color(0xFF4E9F7D);
  static const Color onSuccess = Color(0xFF292929);
  static const Color error = Color(0xFFC0455B);
  static const Color onError = Color(0xFFFFFFFF);

  // Light surface tiers
  static const Color lightSurface = Color(0xFFFAF7FC);
  static const Color lightSurfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color lightSurfaceTint = Color(0xFFE3D8F1);
  static const Color lightOutline = Color(0xFFD1C6AD);

  // Teammate 2 animation & semantic tokens
  static const Color pinGold = Color(0xFFFFB703);
  static const Color pinAmber = Color(0xFFFB8500);
  static const Color warning = Color(0xFFF59E0B);
  static const Color successSoftBg = Color(0xFFECF7F2);
  static const Color errorSoftBg = Color(0xFFFDF0F2);

  static Color ambientShadow([double alpha = 0.12]) =>
      spaceIndigo.withValues(alpha: alpha);

  static LinearGradient primaryButtonGradient(UserRole role) {
    if (role == UserRole.admin) {
      return const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[amethyst, deepNavy],
      );
    }
    return const LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: <Color>[amethyst, spaceIndigo],
    );
  }

  static List<Color> headerGradientColors(UserRole role) {
    if (role == UserRole.admin) {
      return const <Color>[
        Color(0xFFDDC8E8),
        Color(0xFFC4A7D6),
        Color(0xFFE3D8F1),
      ];
    }
    return const <Color>[cottonRose, lilac, lavenderVeil];
  }

  static Color roleAccent(UserRole role) =>
      role == UserRole.admin ? deepNavy : amethyst;

  // Dark surface tiers
  static const Color darkSurface = Color(0xFF011638);
  static const Color darkSurfaceCard = Color(0xFF2E294E);
  static const Color darkSurfaceTint = Color(0xFF0B1D51);
  static const Color darkOnSurface = Color(0xFFFAF7FC);
  static const Color darkOnSurfaceMuted = Color(0xFFE3D8F1);
  static const Color darkOutline = Color(0xFF5D5F71);

  /// Signature header wave gradient (Cotton Rose -> Lilac -> Lavender Veil).
  static const LinearGradient headerWaveGradientLight = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[cottonRose, lilac, lavenderVeil],
  );

  static const LinearGradient headerWaveGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: <Color>[deepNavy, spaceIndigo, prussianBlue],
  );

  /// Primary CTA Pill Button gradient (Amethyst -> Space Indigo).
  static const LinearGradient primaryCtaGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: <Color>[amethyst, spaceIndigo],
  );

  /// Section tile rotation palette & icon mapping from the design kit.
  static ({Color bg, Color fg, IconData icon}) styleForSection(
    String sectionName,
    int index, {
    bool isDark = false,
  }) {
    final lower = sectionName.toLowerCase();
    if (lower.contains('lecture') || lower.contains('class')) {
      return (
        bg: isDark ? amethyst.withValues(alpha: 0.30) : lavenderVeil,
        fg: isDark ? lilac : spaceIndigo,
        icon: Icons.school_rounded,
      );
    }
    if (lower.contains('exam')) {
      return (
        bg: dustyMauve.withValues(alpha: 0.22),
        fg: dustyMauve,
        icon: Icons.edit_note_rounded,
      );
    }
    if (lower.contains('teacher') ||
        lower.contains('office') ||
        lower.contains('faculty')) {
      return (
        bg: rosyTaupe.withValues(alpha: 0.22),
        fg: rosyTaupe,
        icon: Icons.badge_rounded,
      );
    }
    if (lower.contains('lab')) {
      return (
        bg: camel.withValues(alpha: 0.22),
        fg: camel,
        icon: Icons.science_rounded,
      );
    }
    if (lower.contains('facilit') ||
        lower.contains('library') ||
        lower.contains('cafe')) {
      return (
        bg: blueSlate.withValues(alpha: 0.18),
        fg: isDark ? lavenderVeil : blueSlate,
        icon: Icons.local_library_rounded,
      );
    }

    final rotation = <({Color bg, Color fg, IconData icon})>[
      (
        bg: isDark ? amethyst.withValues(alpha: 0.30) : lavenderVeil,
        fg: isDark ? lilac : spaceIndigo,
        icon: Icons.school_rounded,
      ),
      (
        bg: dustyMauve.withValues(alpha: 0.22),
        fg: dustyMauve,
        icon: Icons.edit_note_rounded,
      ),
      (
        bg: rosyTaupe.withValues(alpha: 0.22),
        fg: rosyTaupe,
        icon: Icons.badge_rounded,
      ),
      (
        bg: camel.withValues(alpha: 0.22),
        fg: camel,
        icon: Icons.science_rounded,
      ),
      (
        bg: blueSlate.withValues(alpha: 0.18),
        fg: isDark ? lavenderVeil : blueSlate,
        icon: Icons.apartment_rounded,
      ),
    ];
    return rotation[index % rotation.length];
  }

  static List<BoxShadow> cardShadow({bool isDark = false}) => <BoxShadow>[
        BoxShadow(
          color: isDark
              ? const Color(0x38000000)
              : const Color(0x122E294E),
          blurRadius: 20,
          offset: const Offset(0, 6),
        ),
      ];
}

/// Motion timing and curves shared across Teammate 2's intro & auth animations.
class CampusMotion {
  const CampusMotion._();

  static const Duration stateChange = Duration(milliseconds: 160);
  static const Duration surfaceEnter = Duration(milliseconds: 260);
  static const Duration surfaceExit = Duration(milliseconds: 180);

  static const Curve enterCurve = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve exitCurve = Cubic(0.3, 0.0, 1.0, 1.0);
}

/// Manages UI-level preferences shown across all screens in the UI kit:
/// - Dark Mode toggle (`isDark`)
/// - Roman Urdu / English toggle (`isRomanUrdu` — `EN` / `UR`)
/// - Recently viewed locations list
class UiPreferencesController extends ChangeNotifier {
  bool isDark = false;
  bool isRomanUrdu = false;
  final List<String> _recentLocationIds = <String>[
    'loc-lab-ai',
    'loc-to-cs-hod',
    'loc-lr-101',
  ];

  List<String> get recentLocationIds =>
      List<String>.unmodifiable(_recentLocationIds);

  void toggleDarkMode([bool? value]) {
    isDark = value ?? !isDark;
    notifyListeners();
  }

  void toggleRomanUrdu([bool? value]) {
    isRomanUrdu = value ?? !isRomanUrdu;
    notifyListeners();
  }

  void recordViewedLocation(String locationId) {
    _recentLocationIds.remove(locationId);
    _recentLocationIds.insert(0, locationId);
    if (_recentLocationIds.length > 6) {
      _recentLocationIds.removeRange(6, _recentLocationIds.length);
    }
    notifyListeners();
  }

  String tr(String english, String romanUrdu) =>
      isRomanUrdu ? romanUrdu : english;
}

class CampusTheme {
  CampusTheme._();

  static ThemeData light() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: CampusColors.amethyst,
      onPrimary: CampusColors.onAmethyst,
      secondary: CampusColors.lilac,
      onSecondary: CampusColors.onLilac,
      error: CampusColors.error,
      onError: CampusColors.onError,
      surface: CampusColors.lightSurface,
      onSurface: CampusColors.spaceIndigo,
      outline: CampusColors.lightOutline,
    );

    final textTheme = _buildTextTheme(
      primary: CampusColors.spaceIndigo,
      muted: CampusColors.blueSlate,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: CampusColors.lightSurface,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: CampusColors.lightSurface,
        foregroundColor: CampusColors.spaceIndigo,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.25,
          color: CampusColors.spaceIndigo,
        ),
        iconTheme: const IconThemeData(
          color: CampusColors.spaceIndigo,
          size: 22,
        ),
      ),
      cardTheme: CardThemeData(
        color: CampusColors.lightSurfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: CampusColors.paleOak.withValues(alpha: 0.45),
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFFF2ECF9),
        selectedColor: CampusColors.amethyst,
        side: BorderSide(
          color: CampusColors.paleOak.withValues(alpha: 0.55),
        ),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
          color: CampusColors.spaceIndigo,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          elevation: 0,
          backgroundColor: CampusColors.amethyst,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(88, 48),
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(88, 48),
          foregroundColor: CampusColors.spaceIndigo,
          side: BorderSide(
            color: CampusColors.paleOak.withValues(alpha: 0.85),
            width: 1.2,
          ),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF4F1F8),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 15,
        ),
        hintStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: CampusColors.lavenderGrey,
          letterSpacing: -0.05,
        ),
        labelStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: CampusColors.blueSlate,
          letterSpacing: -0.05,
        ),
        prefixIconColor: CampusColors.blueSlate,
        suffixIconColor: CampusColors.blueSlate,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Color(0xFFE5DFEE),
            width: 1.0,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: Color(0xFFE5DFEE),
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.amethyst,
            width: 1.6,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.error,
            width: 1.5,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.error,
            width: 1.8,
          ),
        ),
      ),
    );
  }

  static ThemeData dark() {
    const colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: CampusColors.lilac,
      onPrimary: CampusColors.prussianBlue,
      secondary: CampusColors.amethyst,
      onSecondary: CampusColors.onAmethyst,
      error: CampusColors.error,
      onError: CampusColors.onError,
      surface: CampusColors.darkSurface,
      onSurface: CampusColors.darkOnSurface,
      outline: CampusColors.darkOutline,
    );

    final textTheme = _buildTextTheme(
      primary: CampusColors.darkOnSurface,
      muted: CampusColors.darkOnSurfaceMuted,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: CampusColors.darkSurface,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: CampusColors.darkSurface,
        foregroundColor: CampusColors.darkOnSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          fontSize: 17.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.25,
          color: CampusColors.darkOnSurface,
        ),
        iconTheme: const IconThemeData(
          color: CampusColors.darkOnSurface,
          size: 22,
        ),
      ),
      cardTheme: CardThemeData(
        color: CampusColors.darkSurfaceCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: CampusColors.darkOutline.withValues(alpha: 0.45),
        thickness: 1,
        space: 1,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        titleTextStyle: textTheme.titleMedium,
        subtitleTextStyle: textTheme.bodySmall,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: CampusColors.darkSurfaceCard,
        selectedColor: CampusColors.amethyst,
        side: BorderSide(
          color: CampusColors.darkOutline.withValues(alpha: 0.65),
        ),
        shape: const StadiumBorder(),
        labelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
          color: CampusColors.darkOnSurface,
        ),
        secondaryLabelStyle: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(double.infinity, 52),
          elevation: 0,
          backgroundColor: CampusColors.amethyst,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(88, 48),
          elevation: 0,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(88, 48),
          foregroundColor: CampusColors.darkOnSurface,
          side: const BorderSide(
            color: CampusColors.darkOutline,
            width: 1.2,
          ),
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF231F3D),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 15,
        ),
        hintStyle: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: CampusColors.darkOnSurfaceMuted.withValues(alpha: 0.65),
          letterSpacing: -0.05,
        ),
        labelStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: CampusColors.darkOnSurfaceMuted,
          letterSpacing: -0.05,
        ),
        prefixIconColor: CampusColors.darkOnSurfaceMuted,
        suffixIconColor: CampusColors.darkOnSurfaceMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.darkOutline,
            width: 1.0,
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.darkOutline,
            width: 1.0,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.lilac,
            width: 1.6,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.error,
            width: 1.5,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(
            color: CampusColors.error,
            width: 1.8,
          ),
        ),
      ),
    );
  }

  static TextTheme _buildTextTheme({
    required Color primary,
    required Color muted,
  }) {
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.4,
        color: primary,
      ),
      displayMedium: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.35,
        color: primary,
      ),
      displaySmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.28,
        letterSpacing: -0.3,
        color: primary,
      ),
      headlineLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.28,
        letterSpacing: -0.3,
        color: primary,
      ),
      headlineMedium: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.3,
        letterSpacing: -0.25,
        color: primary,
      ),
      headlineSmall: TextStyle(
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        height: 1.32,
        letterSpacing: -0.2,
        color: primary,
      ),
      titleLarge: TextStyle(
        fontSize: 17.5,
        fontWeight: FontWeight.w700,
        height: 1.32,
        letterSpacing: -0.25,
        color: primary,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        height: 1.38,
        letterSpacing: -0.15,
        color: primary,
      ),
      titleSmall: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        height: 1.38,
        letterSpacing: -0.1,
        color: primary,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w400,
        height: 1.45,
        letterSpacing: -0.05,
        color: primary,
      ),
      bodyMedium: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
        letterSpacing: -0.05,
        color: primary,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1.38,
        letterSpacing: 0.0,
        color: muted,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.25,
        letterSpacing: -0.05,
        color: primary,
      ),
      labelMedium: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.25,
        letterSpacing: 0.0,
        color: muted,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.1,
        color: muted,
      ),
    );
  }
}

/// CustomPainter that draws the subtle white wave lines on gradient headers and splash screens.
class WavePatternPainter extends CustomPainter {
  final double opacity;

  const WavePatternPainter({this.opacity = 0.24});

  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..color = Colors.white.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final paint2 = Paint()
      ..color = Colors.white.withValues(alpha: opacity * 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final path1 = Path()
      ..moveTo(-20, size.height * 0.25)
      ..cubicTo(
        size.width * 0.25,
        0,
        size.width * 0.60,
        size.height * 0.55,
        size.width + 20,
        size.height * 0.20,
      );

    final path2 = Path()
      ..moveTo(-20, size.height * 0.52)
      ..cubicTo(
        size.width * 0.28,
        size.height * 0.26,
        size.width * 0.65,
        size.height * 0.80,
        size.width + 20,
        size.height * 0.44,
      );

    canvas.drawPath(path1, paint1);
    canvas.drawPath(path2, paint2);
  }

  @override
  bool shouldRepaint(covariant WavePatternPainter oldDelegate) =>
      oldDelegate.opacity != opacity;
}

/// CustomPainter for the Campus Navigator graduation-cap + map-pin logo from `01_intro_splash`.
class CampusLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 64.0;
    final sy = size.height / 64.0;

    final pinPaint = Paint()
      ..color = CampusColors.amethyst
      ..style = PaintingStyle.fill;

    final pinPath = Path()
      ..moveTo(32 * sx, 6 * sy)
      ..cubicTo(20.4 * sx, 6 * sy, 11 * sx, 15.4 * sy, 11 * sx, 27 * sy)
      ..cubicTo(11 * sx, 41.5 * sy, 32 * sx, 58 * sy, 32 * sx, 58 * sy)
      ..cubicTo(32 * sx, 58 * sy, 53 * sx, 41.5 * sy, 53 * sx, 27 * sy)
      ..cubicTo(53 * sx, 15.4 * sy, 43.6 * sx, 6 * sy, 32 * sx, 6 * sy)
      ..close();
    canvas.drawPath(pinPath, pinPaint);

    final capPaint = Paint()
      ..color = CampusColors.lightSurface
      ..style = PaintingStyle.fill;
    final capPath = Path()
      ..moveTo(32 * sx, 16 * sy)
      ..lineTo(44 * sx, 22 * sy)
      ..lineTo(32 * sx, 28 * sy)
      ..lineTo(20 * sx, 22 * sy)
      ..close();
    canvas.drawPath(capPath, capPaint);

    final rimPaint = Paint()
      ..color = CampusColors.lightSurface
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * sx
      ..strokeCap = StrokeCap.round;
    final rimPath = Path()
      ..moveTo(24 * sx, 25 * sy)
      ..lineTo(24 * sx, 31 * sy)
      ..cubicTo(
        24 * sx,
        33.5 * sy,
        27.6 * sx,
        35.5 * sy,
        32 * sx,
        35.5 * sy,
      )
      ..cubicTo(
        36.4 * sx,
        35.5 * sy,
        40 * sx,
        33.5 * sy,
        40 * sx,
        31 * sy,
      )
      ..lineTo(40 * sx, 25 * sy);
    canvas.drawPath(rimPath, rimPaint);

    final dotPaint = Paint()
      ..color = CampusColors.camel
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(32 * sx, 22 * sy), 2.3 * sx, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Signature wave gradient header with rounded bottom sheet corners (`28px`).
class WaveGradientHeader extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool roundBottom;

  const WaveGradientHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 20, 24),
    this.roundBottom = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: isDark
            ? CampusColors.headerWaveGradientDark
            : CampusColors.headerWaveGradientLight,
        borderRadius: roundBottom
            ? const BorderRadius.vertical(bottom: Radius.circular(28))
            : null,
      ),
      child: CustomPaint(
        painter: const WavePatternPainter(),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Primary gradient pill CTA button (`min-h-[48px]`, Amethyst -> Space Indigo gradient).
class GradientPillButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool busy;

  const GradientPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Opacity(
      opacity: enabled ? 1.0 : 0.55,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        decoration: BoxDecoration(
          gradient: CampusColors.primaryCtaGradient,
          borderRadius: BorderRadius.circular(999),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x262E294E),
              blurRadius: 24,
              offset: Offset(0, 8),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: enabled ? onPressed : null,
            borderRadius: BorderRadius.circular(999),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (busy)
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: CampusColors.onAmethyst,
                      ),
                    )
                  else if (icon != null) ...<Widget>[
                    Icon(icon, size: 20, color: CampusColors.onAmethyst),
                    const SizedBox(width: 8),
                  ],
                  if (!busy)
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: CampusColors.onAmethyst,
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
}

/// Deep Navy `#0B1D51` Admin badge with shield icon.
class AdminBadgeChip extends StatelessWidget {
  const AdminBadgeChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: CampusColors.deepNavy,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.shield_rounded,
            size: 14,
            color: CampusColors.onDeepNavy,
          ),
          SizedBox(width: 4),
          Text(
            'Admin',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: CampusColors.onDeepNavy,
            ),
          ),
        ],
      ),
    );
  }
}

/// Route & Verification status badges for Locations.
class LocationStatusBadges extends StatelessWidget {
  final Location location;
  final UiPreferencesController prefs;

  const LocationStatusBadges({
    super.key,
    required this.location,
    required this.prefs,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: location.hasRoute
                ? CampusColors.success
                : CampusColors.camel,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                location.hasRoute
                    ? Icons.check_circle_rounded
                    : Icons.warning_amber_rounded,
                size: 14,
                color: location.hasRoute
                    ? CampusColors.onSuccess
                    : CampusColors.onCamel,
              ),
              const SizedBox(width: 4),
              Text(
                location.hasRoute
                    ? prefs.tr('Route available', 'Rasta maujood hai')
                    : prefs.tr('No route', 'Rasta nahi'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: location.hasRoute
                      ? CampusColors.onSuccess
                      : CampusColors.onCamel,
                ),
              ),
            ],
          ),
        ),
        if (location.verifiedOnSite)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: CampusColors.amethyst.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: CampusColors.amethyst, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.verified_rounded,
                  size: 13,
                  color: CampusColors.amethyst,
                ),
                const SizedBox(width: 4),
                Text(
                  prefs.tr('On-site verified', 'Mauqa par tasdeeq shuda'),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: CampusColors.amethyst,
                  ),
                ),
              ],
            ),
          )
        else if (location.captureSource != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: CampusColors.lavenderVeil,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              prefs.tr('Imported', 'Import shuda'),
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: CampusColors.spaceIndigo,
              ),
            ),
          ),
      ],
    );
  }
}

/// Wavy Center-Hump Floating Pill Bottom Navigation Bar matching the reference UI:
/// - Smooth curved center wave hump (`_WavyCenterHumpNavPainter`) in both Light
///   (`#FFFFFF`) and Dark (`#1E1F28`) themes
/// - 2 icon tabs on the left, 1 glowing purple center `+` orb, 2 icon tabs on the right
/// - Light mode center orb: vibrant violet-purple gradient fill (`#7346FF` -> `#9055A2`)
///   with a crisp white `+` icon and a ring of 16 tiny purple dots around it
/// - Dark mode center orb: dark circular fill (`#23242F`) with a glowing neon-purple
///   border ring (`#855BFF`) and a purple `+` icon
/// - Active tab icon: solid dark/white icon with a glowing purple dot (`5.5px`)
///   directly underneath it.
class FloatingPillNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<({IconData icon, String label, int badgeCount})> items;
  final VoidCallback? onCenterActionTap;
  final IconData centerIcon;
  final String? centerTooltip;

  const FloatingPillNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.onCenterActionTap,
    this.centerIcon = Icons.add_rounded,
    this.centerTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final has5Items = items.length >= 5 && onCenterActionTap == null;

    // Map items into left-2, center orb, right-2
    final leftIndices = has5Items ? const <int>[0, 1] : const <int>[0, 1];
    final rightIndices =
        has5Items ? const <int>[3, 4] : const <int>[2, 3];
    final centerSelected = has5Items && currentIndex == 2;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: SizedBox(
            height: 76,
            child: CustomPaint(
              painter: _WavyCenterHumpNavPainter(isDark: isDark),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: <Widget>[
                    // Left 2 icons
                    for (final idx in leftIndices)
                      if (idx < items.length)
                        Expanded(
                          child: _WavyNavBarIconSlot(
                            item: items[idx],
                            selected: currentIndex == idx,
                            isDark: isDark,
                            onTap: () => onTap(idx),
                          ),
                        ),

                    // Center Glowing Purple Orb inside the raised wave hump
                    SizedBox(
                      width: 72,
                      height: 76,
                      child: Center(
                        child: _GlowingCenterOrbButton(
                          isDark: isDark,
                          selected: centerSelected,
                          icon: centerIcon,
                          tooltip: centerTooltip ??
                              (has5Items ? items[2].label : 'Quick Action'),
                          onTap: () {
                            if (onCenterActionTap != null) {
                              onCenterActionTap!();
                            } else if (has5Items) {
                              onTap(2);
                            }
                          },
                        ),
                      ),
                    ),

                    // Right 2 icons
                    for (final idx in rightIndices)
                      if (idx < items.length)
                        Expanded(
                          child: _WavyNavBarIconSlot(
                            item: items[idx],
                            selected: currentIndex == idx,
                            isDark: isDark,
                            onTap: () => onTap(idx),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WavyNavBarIconSlot extends StatelessWidget {
  final ({IconData icon, String label, int badgeCount}) item;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  const _WavyNavBarIconSlot({
    required this.item,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = isDark ? Colors.white : const Color(0xFF1E1F28);
    final inactiveColor =
        isDark ? const Color(0xFF9C9DAE) : const Color(0xFF3E3F4D);
    const dotColor = Color(0xFF7B4DFF);

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 4),
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: <Widget>[
              Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    item.icon,
                    size: 24,
                    color: selected ? activeColor : inactiveColor,
                  ),
                  const SizedBox(height: 5),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: selected ? 5.5 : 0,
                    height: selected ? 5.5 : 0,
                    decoration: const BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
              if (item.badgeCount > 0)
                Positioned(
                  top: 2,
                  right: 14,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: CampusColors.error,
                      shape: BoxShape.circle,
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

class _GlowingCenterOrbButton extends StatelessWidget {
  final bool isDark;
  final bool selected;
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _GlowingCenterOrbButton({
    required this.isDark,
    required this.selected,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 64,
          height: 64,
          child: CustomPaint(
            painter: _CenterOrbHaloPainter(isDark: isDark),
            child: Center(
              child: Container(
                width: 46,
                height: 46,
                decoration: isDark
                    ? BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF21222C),
                        border: Border.all(
                          color: const Color(0xFF7E57FF),
                          width: 2.2,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color:
                                const Color(0xFF7E57FF).withValues(alpha: 0.45),
                            blurRadius: 14,
                            spreadRadius: 1,
                          ),
                        ],
                      )
                    : BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: <Color>[
                            Color(0xFF8E64FF),
                            Color(0xFF6938FB),
                          ],
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.65),
                          width: 1.5,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color:
                                const Color(0xFF7346FF).withValues(alpha: 0.36),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                child: Icon(
                  icon,
                  size: 25,
                  color: isDark ? const Color(0xFF8E68FF) : Colors.white,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CenterOrbHaloPainter extends CustomPainter {
  final bool isDark;

  const _CenterOrbHaloPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    if (isDark) return;
    // Delicate ring of 16 tiny purple dots around the light-mode center orb
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.45;
    final dotPaint = Paint()
      ..color = const Color(0xFF7B4DFF).withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    const dotCount = 16;
    for (int i = 0; i < dotCount; i++) {
      final angle = (i * 2 * math.pi) / dotCount;
      final offset = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      canvas.drawCircle(offset, 1.15, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CenterOrbHaloPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

class _WavyCenterHumpNavPainter extends CustomPainter {
  final bool isDark;

  const _WavyCenterHumpNavPainter({required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const topY = 12.0; // Normal pill top edge; center hump rises to y = 1.0
    final pillH = h - topY;
    final r = pillH / 2;
    final cx = w / 2;

    final path = Path()
      ..moveTo(r, topY)
      ..lineTo(cx - 64, topY)
      // Smooth wave dip then raised center hump
      ..cubicTo(
        cx - 38,
        topY + 2.5,
        cx - 28,
        1.0,
        cx,
        1.0,
      )
      ..cubicTo(
        cx + 28,
        1.0,
        cx + 38,
        topY + 2.5,
        cx + 64,
        topY,
      )
      ..lineTo(w - r, topY)
      ..arcToPoint(
        Offset(w - r, h),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..lineTo(r, h)
      ..arcToPoint(
        Offset(r, topY),
        radius: Radius.circular(r),
        clockwise: true,
      )
      ..close();

    // Soft ambient shadow
    canvas.drawShadow(
      path,
      isDark
          ? Colors.black.withValues(alpha: 0.65)
          : const Color(0xFF2E294E).withValues(alpha: 0.22),
      14,
      true,
    );

    final fillPaint = Paint()
      ..color = isDark ? const Color(0xFF1F2029) : Colors.white
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : const Color(0xFFE9E2F4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _WavyCenterHumpNavPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}

/// Left NavigationRail (`>= 600dp` tablet/desktop layout from `29a_tablet_home`).
/// Scrollable vertically so landscape screens never overflow.
class TabletNavigationRail extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<({IconData icon, String label, int badgeCount})> items;
  final String initials;
  final VoidCallback? onAvatarTap;

  const TabletNavigationRail({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    required this.initials,
    this.onAvatarTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 96,
      decoration: BoxDecoration(
        color: isDark
            ? CampusColors.darkSurfaceCard
            : CampusColors.lightSurfaceCard,
        border: Border(
          right: BorderSide(
            color: (isDark ? CampusColors.darkOutline : CampusColors.paleOak)
                .withValues(alpha: 0.5),
          ),
        ),
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: CampusColors.amethyst,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'CN',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: CampusColors.onAmethyst,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ...List<Widget>.generate(items.length, (index) {
                final item = items[index];
                final selected = index == currentIndex;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    onTap: () => onTap(index),
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 68,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(
                        color: selected
                            ? CampusColors.amethyst
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: <Widget>[
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                item.icon,
                                size: 22,
                                color: selected
                                    ? CampusColors.onAmethyst
                                    : (isDark
                                        ? CampusColors.darkOnSurfaceMuted
                                        : CampusColors.blueSlate),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: selected
                                      ? CampusColors.onAmethyst
                                      : (isDark
                                          ? CampusColors.darkOnSurfaceMuted
                                          : CampusColors.blueSlate),
                                ),
                              ),
                            ],
                          ),
                          if (item.badgeCount > 0)
                            Positioned(
                              top: -2,
                              right: 10,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: const BoxDecoration(
                                  color: CampusColors.error,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
              InkWell(
                onTap: onAvatarTap,
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: CampusColors.lavenderVeil,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: CampusColors.spaceIndigo,
                    ),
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
