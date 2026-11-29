import 'constants.dart';

/// Pure validation and normalization helpers for UniBus.
/// Unit-tested in `test/validators_test.dart`.
class UniBusValidators {
  UniBusValidators._();

  static final RegExp _e164Regex = RegExp(r'^\+[1-9][0-9]{6,14}$');
  static final RegExp _busNumberRegex = RegExp(r'^[A-Za-z0-9]{1,10}$');
  static final RegExp _numberPlateRegex =
      RegExp(r'^[A-Z0-9][A-Z0-9 -]{2,14}$');
  static final RegExp _driverLoginIdRegex =
      RegExp(r'^[a-z0-9][a-z0-9._-]{3,29}$');
  static final RegExp _joinCodeRegex = RegExp(r'^[A-Z0-9]{4,20}$');

  /// Normalizes a phone number input into strict E.164 format (`+<digits>`)
  /// using [defaultCountryCode] (defaults to `kDefaultCountryCode = '+92'`).
  ///
  /// Handles formats such as:
  /// - `03001234567` (with `+92`) -> `+923001234567`
  /// - `3001234567` (with `+92`) -> `+923001234567`
  /// - `+923001234567` -> `+923001234567`
  /// - `00923001234567` -> `+923001234567`
  /// - `0300-123 4567` -> `+923001234567`
  ///
  /// Throws [FormatException] if the phone number is invalid or belongs to a
  /// country code not in [allowedCountryCodes].
  static String normalizePhoneToE164(
    String rawInput, {
    String defaultCountryCode = kDefaultCountryCode,
    List<String> allowedCountryCodes = kAllowedCountryCodes,
  }) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Please enter a phone number.');
    }

    // Strip spaces, dashes, parentheses, and dots.
    String cleaned = trimmed.replaceAll(RegExp(r'[\s\-\(\)\.]'), '');
    if (cleaned.isEmpty) {
      throw const FormatException('Please enter a valid phone number.');
    }

    String cc = defaultCountryCode.trim();
    if (!cc.startsWith('+')) {
      cc = '+$cc';
    }
    final ccDigits = cc.substring(1);

    String candidate;
    if (cleaned.startsWith('+')) {
      candidate = '+${cleaned.substring(1).replaceAll(RegExp(r'[^0-9]'), '')}';
      // Handle +920300... where user typed a leading trunk 0 after country code
      if (candidate.startsWith('+$ccDigits' '0')) {
        candidate = '+$ccDigits${candidate.substring(ccDigits.length + 2)}';
      }
    } else if (cleaned.startsWith('00')) {
      final after00 = cleaned.substring(2);
      if (RegExp(r'[^0-9]').hasMatch(after00)) {
        throw const FormatException('Phone number can only contain digits.');
      }
      candidate = '+$after00';
      if (candidate.startsWith('+$ccDigits' '0')) {
        candidate = '+$ccDigits${candidate.substring(ccDigits.length + 2)}';
      }
    } else {
      if (RegExp(r'[^0-9]').hasMatch(cleaned)) {
        throw const FormatException('Phone number can only contain digits.');
      }
      if (cleaned.startsWith('0')) {
        // Trunk prefix 0 -> replace with default country code
        candidate = '+$ccDigits${cleaned.substring(1)}';
      } else if (cleaned.startsWith(ccDigits) && cleaned.length >= 11) {
        candidate = '+$cleaned';
      } else {
        candidate = '+$ccDigits$cleaned';
      }
    }

    if (!_e164Regex.hasMatch(candidate)) {
      throw const FormatException(
        'Enter a valid phone number (e.g., 0300 1234567).',
      );
    }

    // Pakistan (+92) mobile numbers must be +92 followed by 10 digits starting with 3
    if (candidate.startsWith('+92')) {
      final national = candidate.substring(3);
      if (national.length != 10) {
        throw const FormatException(
          'Pakistan phone numbers must have 10 digits after +92 (e.g., 0300 1234567).',
        );
      }
    }

    final matchedAllowed = allowedCountryCodes.any(
      (code) => candidate.startsWith(code.startsWith('+') ? code : '+$code'),
    );
    if (!matchedAllowed) {
      throw FormatException(
        'Country code not supported. Allowed: ${allowedCountryCodes.join(', ')}',
      );
    }

    return candidate;
  }

  /// Non-throwing helper that returns normalized E.164 phone or null.
  static String? tryNormalizePhoneToE164(
    String rawInput, {
    String defaultCountryCode = kDefaultCountryCode,
    List<String> allowedCountryCodes = kAllowedCountryCodes,
  }) {
    try {
      return normalizePhoneToE164(
        rawInput,
        defaultCountryCode: defaultCountryCode,
        allowedCountryCodes: allowedCountryCodes,
      );
    } on FormatException {
      return null;
    }
  }

  /// Normalizes and validates a bus number (`1..10` alphanumeric characters, UPPERCASE).
  /// Examples: `"12"` -> `"12"`, `"bus12"` -> `"BUS12"`, `"7b"` -> `"7B"`, `"A"` -> `"A"`.
  static String normalizeBusNumber(String raw) {
    final cleaned = raw.trim().toUpperCase();
    if (!_busNumberRegex.hasMatch(cleaned)) {
      throw const FormatException(
        'Bus number must be 1-10 letters or digits (e.g., 12, 7B, A1).',
      );
    }
    return cleaned;
  }

  static bool isValidBusNumber(String raw) {
    return _busNumberRegex.hasMatch(raw.trim());
  }

  /// Normalizes and validates a vehicle number plate (`3..15` uppercase letters/digits/spaces/hyphens).
  /// Collapses multiple spaces into a single space.
  static String normalizeNumberPlate(String raw) {
    final collapsed =
        raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    if (!_numberPlateRegex.hasMatch(collapsed)) {
      throw const FormatException(
        'Number plate must be 3-15 characters (letters, digits, spaces, or hyphens, e.g., ICT-4821).',
      );
    }
    return collapsed;
  }

  static bool isValidNumberPlate(String raw) {
    final collapsed =
        raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
    return _numberPlateRegex.hasMatch(collapsed);
  }

  /// Normalizes and validates a driver login ID (`^[a-z0-9][a-z0-9._-]{3,29}$`).
  static String normalizeDriverLoginId(String raw) {
    final cleaned = raw.trim().toLowerCase();
    if (!_driverLoginIdRegex.hasMatch(cleaned)) {
      throw const FormatException(
        'Driver Login ID must be 4-30 lowercase letters, numbers, dots, underscores, or hyphens.',
      );
    }
    return cleaned;
  }

  static bool isValidDriverLoginId(String raw) {
    return _driverLoginIdRegex.hasMatch(raw.trim().toLowerCase());
  }

  /// Converts a driver login ID into its synthetic non-routable auth email.
  static String driverSyntheticEmail(String loginId) {
    final normalized = normalizeDriverLoginId(loginId);
    return '$normalized@$kDriverSyntheticDomain';
  }

  /// Normalizes and validates a university join code (`4..20` uppercase alphanumeric).
  static String normalizeJoinCode(String raw) {
    final cleaned = raw.trim().toUpperCase();
    if (!_joinCodeRegex.hasMatch(cleaned)) {
      throw const FormatException(
        'Join code must be 4-20 letters or numbers.',
      );
    }
    return cleaned;
  }

  /// Validates strong password rules for admin-assigned or admin-reset passwords.
  static String? validateStrongPassword(String raw) {
    if (raw.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(raw) || !RegExp(r'[0-9]').hasMatch(raw)) {
      return 'Password must include both letters and numbers.';
    }
    return null;
  }
}
