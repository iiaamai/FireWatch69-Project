import '../password_policy.dart';

final _phMobile = RegExp(r'^(09\d{9}|639\d{9})$');

String? requiredText(String value, String message) {
  if (value.trim().isEmpty) return message;
  return null;
}

String? emailError(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Enter your email.';
  if (!v.contains('@')) return 'Enter a valid email.';
  return null;
}

String? loginEmailError(String value) {
  final v = value.trim();
  if (v.isEmpty) return 'Enter your email.';
  if (!v.contains('@')) return 'Enter a valid email.';
  return null;
}

String? loginPasswordError(String value) {
  if (value.isEmpty) return 'Enter your password.';
  if (value.length < 8) return 'Password must be at least 8 characters.';
  return null;
}

String? passwordPolicyError(String value) {
  if (value.isEmpty) return 'Enter a password.';
  for (final check in passwordChecks) {
    if (!check.test(value)) return 'Must have ${check.label.toLowerCase()}.';
  }
  return null;
}

String? confirmPasswordError(String password, String confirm) {
  if (confirm.isEmpty) return 'Confirm your password.';
  if (confirm != password) return 'Passwords do not match.';
  return null;
}

/// Optional unless filled; then must be PH mobile.
String? optionalPhoneError(String value) {
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return null;
  if (!_phMobile.hasMatch(digits)) {
    return 'Enter an 11-digit mobile number (09XX XXX XXXX).';
  }
  return null;
}

String? requiredPhoneError(String value) {
  final digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.isEmpty) return 'Enter your mobile number.';
  if (!_phMobile.hasMatch(digits)) {
    return 'Enter an 11-digit mobile number (09XX XXX XXXX).';
  }
  return null;
}

String? requiredNameError(String value, {int minLength = 2}) {
  if (value.trim().length < minLength) return 'Enter your name or a display name.';
  return null;
}
