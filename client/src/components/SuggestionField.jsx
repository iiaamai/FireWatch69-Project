import { useRef, useState } from 'react';
import { ChevronDownIcon, ChevronUpIcon, SearchIcon } from 'lucide-react';
import { DropdownList } from './DropdownList.jsx';

export function SuggestionField({ value, onChange, options = [], onSelect, placeholder, label = 'Search', onEnter,
  loading = false, error = '', emptyMessage = 'No results found. Try a different search.' }) {
  const [expanded, setExpanded] = useState(false);
  const listRef = useRef(null);
  const Icon = expanded ? ChevronUpIcon : ChevronDownIcon;
  return <div className="relative min-w-0 flex-1" onBlur={(event) => {
    if (!event.currentTarget.contains(event.relatedTarget)) setExpanded(false);
  }}>
    <div className="flex items-center rounded-md border border-neutral-border bg-neutral-surface">
      <SearchIcon aria-hidden="true" className="ml-3 h-4 w-4 shrink-0 text-neutral-text-muted" />
      <input aria-label={label} value={value} placeholder={placeholder}
        onChange={(event) => { onChange(event.target.value); setExpanded(true); }}
        onFocus={() => setExpanded(true)}
        onKeyDown={(event) => {
          if (event.key === 'Escape') { event.stopPropagation(); setExpanded(false); }
          if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
            const items = listRef.current?.querySelectorAll('[role="option"]');
            if (expanded && items?.length) {
              event.preventDefault();
              items[event.key === 'ArrowDown' ? 0 : items.length - 1].focus();
            }
          }
          if (event.key === 'Enter') {
            if (listRef.current?.querySelector('[role="option"]:focus')) return;
            if (expanded && options.length) {
              event.preventDefault();
              onSelect(options[0]);
              setExpanded(false);
            } else {
              event.preventDefault();
              setExpanded(false);
              onEnter?.();
            }
          }
        }}
        className="min-w-0 flex-1 bg-transparent p-2 text-sm outline-none" />
      <button type="button" aria-label={expanded ? 'Collapse suggestions' : 'Expand suggestions'}
        aria-expanded={expanded} onClick={() => setExpanded((v) => !v)}
        className="p-2 text-neutral-text-muted"><Icon className="h-4 w-4" /></button>
    </div>
    {expanded && !loading && !error && options.length > 0 && <DropdownList listRef={listRef} label={label} options={options}
      onSelect={(option) => { setExpanded(false); onSelect(option); }}
      className="absolute left-0 right-0 top-full z-30 mt-1 max-h-48 rounded-md border border-neutral-border bg-neutral-surface shadow-lg" />}
    {expanded && (loading || error || (value.trim().length >= 2 && options.length === 0)) &&
      <div role={error ? 'alert' : 'status'}
        className="absolute left-0 right-0 top-full z-30 mt-1 rounded-md border border-neutral-border bg-neutral-surface px-3 py-2 text-sm text-neutral-text-muted shadow-lg">
        {loading ? 'Searching…' : error || emptyMessage}
      </div>}
  </div>;
}
