import { cn } from '../utils/cn.js';

export function Checkbox({
  label,
  checked = false,
  onChange,
  size = 'md',
  disabled = false,
  className = '',
  onDark = false,
}) {
  const box = size === 'sm' ? 'h-3.5 w-3.5' : 'h-4 w-4';
  return (
    <label
      className={cn(
        'inline-flex items-start gap-2 text-sm',
        disabled ? 'cursor-not-allowed opacity-60' : 'cursor-pointer',
        onDark ? 'text-neutral-on-dark' : 'text-neutral-text',
        className,
      )}
    >
      <input
        type="checkbox"
        checked={checked}
        disabled={disabled}
        onChange={onChange}
        className={cn('mt-0.5 accent-neutral-active disabled:cursor-not-allowed', box)}
      />
      {label ? <span>{label}</span> : null}
    </label>
  );
}
