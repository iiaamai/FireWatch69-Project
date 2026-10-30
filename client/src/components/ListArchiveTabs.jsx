import { ArchiveIcon, CircleCheckIcon } from 'lucide-react';

/** Active vs archived list toggle (system admin archive browser). */
export function ListArchiveTabs({ value, onChange, className = 'mb-4' }) {
  const tabs = [
    { id: 'active', label: 'Active', Icon: CircleCheckIcon },
    { id: 'archived', label: 'Archived', Icon: ArchiveIcon },
  ];

  return (
    <div className={`flex flex-wrap gap-1.5 ${className}`} role="group" aria-label="Record view">
      {tabs.map(({ id, label, Icon }) => (
        <button
          key={id}
          type="button"
          aria-pressed={value === id}
          onClick={() => onChange(id)}
          className={`chip inline-flex items-center gap-1.5 ${value === id ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border bg-neutral-surface text-neutral-text-muted hover:bg-neutral-bg'}`}
        >
          <Icon className="h-4 w-4 shrink-0" aria-hidden="true" />
          {label}
        </button>
      ))}
    </div>
  );
}
