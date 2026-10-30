export const PASSWORD_CHECKS = [
  { id: 'length', label: 'At least 8 characters', test: (p) => p.length >= 8 },
  { id: 'upper', label: 'One uppercase letter', test: (p) => /[A-Z]/.test(p) },
  { id: 'lower', label: 'One lowercase letter', test: (p) => /[a-z]/.test(p) },
  { id: 'digit', label: 'One number', test: (p) => /[0-9]/.test(p) },
  { id: 'special', label: 'One special character', test: (p) => /[^A-Za-z0-9]/.test(p) },
];

export function evaluatePasswordRequirements(password) {
  const value = password ?? '';
  return PASSWORD_CHECKS.map((check) => ({
    ...check,
    met: check.test(value),
  }));
}

export function passwordRequirementsMet(password) {
  return evaluatePasswordRequirements(password).every((c) => c.met);
}

export function passwordPolicyError(password) {
  if (passwordRequirementsMet(password)) return null;
  return 'Password must meet all requirements below.';
}

export function passwordFormReady(password, { confirmPassword, requireConfirm = false } = {}) {
  if (!passwordRequirementsMet(password)) return false;
  if (requireConfirm && confirmPassword !== password) return false;
  return true;
}
