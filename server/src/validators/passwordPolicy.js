import { z } from 'zod';

const HAS_UPPER = /[A-Z]/;
const HAS_LOWER = /[a-z]/;
const HAS_DIGIT = /[0-9]/;
const HAS_SPECIAL = /[^A-Za-z0-9]/;

export function passwordMeetsPolicy(value) {
  if (typeof value !== 'string') return false;
  return (
    value.length >= 8 &&
    HAS_UPPER.test(value) &&
    HAS_LOWER.test(value) &&
    HAS_DIGIT.test(value) &&
    HAS_SPECIAL.test(value)
  );
}

export const passwordPolicyMessage =
  'Password must be at least 8 characters and include uppercase, lowercase, a number, and a special character.';

export const passwordPolicySchema = z.string().refine(passwordMeetsPolicy, {
  message: passwordPolicyMessage,
});
