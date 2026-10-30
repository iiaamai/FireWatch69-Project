import { CheckCircle2Icon, CircleIcon } from 'lucide-react';
import { evaluatePasswordRequirements } from '../utils/password.js';

export { passwordFormReady } from '../utils/password.js';

export function PasswordRequirements({ password, confirmPassword, className = '' }) {
  const checks = evaluatePasswordRequirements(password ?? '');

  const matchMet = confirmPassword === undefined ? true : confirmPassword.length > 0 && confirmPassword === password;
  const rows =
    confirmPassword !== undefined
      ? [
          ...checks,
          {
            id: 'match',
            label: 'Passwords match',
            met: matchMet,
          },
        ]
      : checks;

  return (
    <ul className={`space-y-1.5 text-xs ${className}`} aria-live="polite">
      {rows.map(({ id, label, met }) => (
        <li
          key={id}
          className={`flex items-center gap-2 ${met ? 'font-medium text-team-available-text' : 'text-neutral-text-muted'}`}
        >
          {met ? (
            <CheckCircle2Icon className="h-3.5 w-3.5 shrink-0" aria-hidden="true" />
          ) : (
            <CircleIcon className="h-3.5 w-3.5 shrink-0 opacity-50" aria-hidden="true" />
          )}
          {label}
        </li>
      ))}
    </ul>
  );
}
