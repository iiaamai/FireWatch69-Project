import { cn } from '../utils/cn.js';

const sizes = {
  small: 'h-8 px-2.5 text-sm',
  md: 'h-9 px-3 text-sm',
  large: 'h-11 px-3.5 text-base',
};

export function Input({
  id,
  label,
  type = 'text',
  value,
  onChange,
  error,
  helperText,
  startAdornment,
  size = 'md',
  className = '',
  onDark = false,
  disabled,
  ...props
}) {
  const describedBy = error ? `${id}-error` : helperText ? `${id}-help` : undefined;
  return (
    <div className={cn('w-full', className)}>
      {label && (
        <label
          htmlFor={id}
          className={cn(
            'mb-1 block text-sm font-medium',
            onDark ? 'text-neutral-on-dark' : 'text-neutral-text',
          )}
        >
          {label}
        </label>
      )}
      <div className="relative">
        {startAdornment && (
          <span
            className={cn(
              'pointer-events-none absolute inset-y-0 left-2.5 flex items-center',
              onDark ? 'text-neutral-on-dark/70' : 'text-neutral-text-muted',
            )}
          >
            {startAdornment}
          </span>
        )}
        <input
          id={id}
          type={type}
          value={value}
          onChange={onChange}
          disabled={disabled}
          aria-invalid={Boolean(error)}
          aria-describedby={describedBy}
          className={cn(
            'w-full cursor-text rounded-md border focus:outline-none focus:ring-2 disabled:cursor-not-allowed',
            onDark
              ? 'border-neutral-on-dark/25 bg-neutral-on-dark/10 text-neutral-on-dark placeholder:text-neutral-on-dark/45 disabled:bg-neutral-on-dark/5 disabled:text-neutral-on-dark/50'
              : 'bg-neutral-surface text-neutral-text placeholder:text-neutral-text-muted disabled:bg-neutral-bg disabled:text-neutral-text-muted',
            error
              ? 'border-alert-critical-border focus:border-primary focus:ring-alert-critical-bg'
              : onDark
                ? 'focus:border-neutral-on-dark/60 focus:ring-neutral-on-dark/20'
                : 'border-neutral-border focus:border-neutral-text-muted focus:ring-neutral-border',
            !error && !onDark && 'border-neutral-border',
            sizes[size] ?? sizes.md,
            startAdornment && 'pl-8',
          )}
          {...props}
        />
      </div>
      {error ? (
        <p id={`${id}-error`} className="mt-1 text-xs text-alert-critical-text">
          {error}
        </p>
      ) : helperText ? (
        <p id={`${id}-help`} className="mt-1 text-xs text-neutral-text-muted">
          {helperText}
        </p>
      ) : null}
    </div>
  );
}
