import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { CheckIcon, ChevronDownIcon, SearchIcon, XIcon } from 'lucide-react';
import { cn } from '../utils/cn.js';

const MENU_GAP = 4;
const MENU_Z = 60;
const MENU_LIST_MAX = 224;

export function Select({
  label,
  required,
  value,
  onChange,
  options = [],
  error,
  placeholder = 'Select…',
  multiple = false,
  searchable = false,
  disabled = false,
}) {
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState('');
  const [menuStyle, setMenuStyle] = useState(null);
  const rootRef = useRef(null);
  const triggerRef = useRef(null);
  const menuRef = useRef(null);

  const updateMenuPosition = useCallback(() => {
    const trigger = triggerRef.current;
    if (!trigger) return;

    const rect = trigger.getBoundingClientRect();
    const searchBlock = searchable ? 44 : 0;
    const maxTotal = Math.min(MENU_LIST_MAX + searchBlock, window.innerHeight - 16);
    const spaceBelow = window.innerHeight - rect.bottom - MENU_GAP;
    const spaceAbove = rect.top - MENU_GAP;
    const openUp = spaceBelow < 160 && spaceAbove > spaceBelow;

    if (openUp) {
      setMenuStyle({
        left: rect.left,
        width: rect.width,
        bottom: window.innerHeight - rect.top + MENU_GAP,
        maxHeight: Math.min(maxTotal, spaceAbove),
      });
    } else {
      setMenuStyle({
        left: rect.left,
        width: rect.width,
        top: rect.bottom + MENU_GAP,
        maxHeight: Math.min(maxTotal, spaceBelow),
      });
    }
  }, [searchable]);

  const selectedValues = multiple ? (Array.isArray(value) ? value : []) : value;
  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase();
    if (!q) return options;
    return options.filter((opt) => String(opt.label).toLowerCase().includes(q));
  }, [options, query]);

  useEffect(() => {
    if (!open) {
      setMenuStyle(null);
      return undefined;
    }
    updateMenuPosition();
    window.addEventListener('resize', updateMenuPosition);
    window.addEventListener('scroll', updateMenuPosition, true);
    return () => {
      window.removeEventListener('resize', updateMenuPosition);
      window.removeEventListener('scroll', updateMenuPosition, true);
    };
  }, [open, updateMenuPosition, query, options.length]);

  useEffect(() => {
    if (!open) return undefined;
    const onClick = (event) => {
      const target = event.target;
      if (rootRef.current?.contains(target)) return;
      if (menuRef.current?.contains(target)) return;
      setOpen(false);
    };
    document.addEventListener('mousedown', onClick);
    return () => document.removeEventListener('mousedown', onClick);
  }, [open]);

  const selectedLabels = multiple
    ? options.filter((opt) => selectedValues.includes(opt.value)).map((opt) => opt.label)
    : options.find((opt) => opt.value === value)?.label;

  const toggle = (next) => {
    if (multiple) {
      const current = Array.isArray(value) ? value : [];
      const updated = current.includes(next)
        ? current.filter((item) => item !== next)
        : [...current, next];
      onChange?.(updated);
    } else {
      onChange?.(next);
      setOpen(false);
    }
  };

  const menu =
    open && menuStyle && typeof document !== 'undefined'
      ? createPortal(
          <div
            ref={menuRef}
            className="fixed z-[60] flex flex-col overflow-hidden rounded-md border border-neutral-border bg-neutral-surface shadow-lg"
            style={{
              left: menuStyle.left,
              width: menuStyle.width,
              top: menuStyle.top,
              bottom: menuStyle.bottom,
              maxHeight: menuStyle.maxHeight,
              zIndex: MENU_Z,
            }}
          >
            {searchable && (
              <div className="flex shrink-0 items-center gap-2 border-b border-neutral-border px-2 py-1.5">
                <SearchIcon className="h-3.5 w-3.5 text-neutral-text-muted" />
                <input
                  value={query}
                  onChange={(event) => setQuery(event.target.value)}
                  className="w-full bg-transparent text-sm outline-none"
                  placeholder="Search"
                />
                {query && (
                  <button type="button" onClick={() => setQuery('')} aria-label="Clear search">
                    <XIcon className="h-3.5 w-3.5 text-neutral-text-muted" />
                  </button>
                )}
              </div>
            )}
            <ul role="listbox" className="min-h-0 flex-1 overflow-y-auto py-1">
              {filtered.length ? (
                filtered.map((opt) => {
                  const selected = multiple
                    ? selectedValues.includes(opt.value)
                    : value === opt.value;
                  return (
                    <li key={String(opt.value)}>
                      <button
                        type="button"
                        onClick={() => toggle(opt.value)}
                        className={cn(
                          'flex w-full items-center justify-between px-3 py-2 text-left text-sm hover:bg-neutral-bg',
                          selected && 'bg-neutral-bg font-medium',
                        )}
                      >
                        {opt.label}
                        {selected && <CheckIcon className="h-3.5 w-3.5" />}
                      </button>
                    </li>
                  );
                })
              ) : (
                <li className="px-3 py-2 text-sm text-neutral-text-muted">No options</li>
              )}
            </ul>
          </div>,
          document.body,
        )
      : null;

  return (
    <div className="w-full" ref={rootRef}>
      {label && (
        <p className="mb-1 text-sm font-medium text-neutral-text">
          {label}
          {required ? <span className="text-primary"> *</span> : null}
        </p>
      )}
      <button
        ref={triggerRef}
        type="button"
        disabled={disabled}
        onClick={() => setOpen((prev) => !prev)}
        className={cn(
          'flex h-9 w-full items-center justify-between gap-2 rounded-md border bg-neutral-surface px-2.5 text-left text-sm focus:outline-none focus-visible:ring-2 focus-visible:ring-neutral-border disabled:bg-neutral-bg',
          error ? 'border-alert-critical-border' : 'border-neutral-border',
          !selectedLabels || (multiple && !selectedLabels.length) ? 'text-neutral-text-muted' : 'text-neutral-text',
        )}
        aria-haspopup="listbox"
        aria-expanded={open}
      >
        <span className="min-w-0 truncate">
          {multiple
            ? selectedLabels.length
              ? selectedLabels.join(', ')
              : placeholder
            : selectedLabels ?? placeholder}
        </span>
        <ChevronDownIcon className="h-4 w-4 shrink-0 text-neutral-text-muted" />
      </button>
      {menu}
      {error && <p className="mt-1 text-xs text-alert-critical-text">{error}</p>}
    </div>
  );
}
