import { useRef } from 'react';
import { CheckIcon } from 'lucide-react';
import { cn } from '../utils/cn.js';

export function DropdownList({ options = [], isSelected, onSelect, emptyText = 'No options', multiple = false, className, label = 'Options', listRef }) {
  const localList = useRef(null);
  const list = listRef ?? localList;
  function navigate(event) {
    if (!['ArrowDown', 'ArrowUp', 'Home', 'End'].includes(event.key)) return;
    const buttons = Array.from(list.current?.querySelectorAll('button') ?? []);
    if (!buttons.length) return;
    event.preventDefault();
    const index = buttons.indexOf(document.activeElement);
    const next = event.key === 'Home' ? 0 : event.key === 'End' ? buttons.length - 1
      : event.key === 'ArrowDown' ? (index + 1) % buttons.length
      : (index <= 0 ? buttons.length - 1 : index - 1);
    buttons[next].focus();
  }
  return (
    <ul ref={list} role="listbox" aria-label={label} aria-multiselectable={multiple || undefined}
      onKeyDown={navigate} className={cn('min-h-0 overflow-y-auto py-1', className)}>
      {options.length ? options.map((option) => {
        const selected = Boolean(isSelected?.(option));
        return <li key={String(option.value)} role="presentation">
          <button type="button" role="option" aria-selected={selected} onClick={() => onSelect(option)}
            className={cn('flex w-full items-center justify-between gap-2 px-3 py-2 text-left text-sm hover:bg-neutral-bg focus-visible:bg-neutral-bg focus-visible:outline-none', selected && 'bg-neutral-bg font-medium')}>
            <span className="min-w-0 break-words">{option.label}</span>
            {selected && <CheckIcon className="h-3.5 w-3.5 shrink-0" />}
          </button>
        </li>;
      }) : <li className="px-3 py-2 text-sm text-neutral-text-muted">{emptyText}</li>}
    </ul>
  );
}
