class PasswordCheck {
  const PasswordCheck({required this.id, required this.label, required this.test});

  final String id;
  final String label;
  final bool Function(String password) test;
}

final passwordChecks = [
  PasswordCheck(id: 'length', label: 'At least 8 characters', test: (p) => p.length >= 8),
  PasswordCheck(id: 'upper', label: 'One uppercase letter', test: (p) => RegExp(r'[A-Z]').hasMatch(p)),
  PasswordCheck(id: 'lower', label: 'One lowercase letter', test: (p) => RegExp(r'[a-z]').hasMatch(p)),
  PasswordCheck(id: 'digit', label: 'One number', test: (p) => RegExp(r'[0-9]').hasMatch(p)),
  PasswordCheck(id: 'special', label: 'One special character', test: (p) => RegExp(r'[^A-Za-z0-9]').hasMatch(p)),
];

bool passwordMeetsPolicy(String password) {
  return passwordChecks.every((c) => c.test(password));
}

List<({String id, String label, bool met})> evaluatePasswordRequirements(String password) {
  return passwordChecks
      .map((c) => (id: c.id, label: c.label, met: c.test(password)))
      .toList();
}

bool passwordFormReady(String password, {String? confirmPassword, bool requireConfirm = false}) {
  if (!passwordMeetsPolicy(password)) return false;
  if (requireConfirm && confirmPassword != password) return false;
  return true;
}
