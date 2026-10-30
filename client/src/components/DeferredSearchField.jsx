import { useEffect, useState } from 'react';
import { SearchIcon } from 'lucide-react';
import { Input } from './Input.jsx';
import { Button } from './Button.jsx';
import { cn } from '../utils/cn.js';

export function DeferredSearchField({
  value = '',
  onSearch,
  placeholder,
  label,
  className = '',
  inputClassName = '',
  'aria-label': ariaLabel = 'Search',
}) {
  const [draft, setDraft] = useState(value);

  useEffect(() => {
    setDraft(value);
  }, [value]);

  const submit = () => {
    onSearch(draft);
  };

  return (
    <div className={cn('flex flex-col gap-2 sm:flex-row sm:items-end', className)}>
      <Input
        className={cn('min-w-0 flex-1', inputClassName)}
        label={label}
        placeholder={placeholder}
        value={draft}
        onChange={(e) => setDraft(e.target.value)}
        onKeyDown={(e) => {
          if (e.key === 'Enter') {
            e.preventDefault();
            submit();
          }
        }}
        startAdornment={<SearchIcon className="h-4 w-4" />}
        aria-label={ariaLabel}
      />
      <Button type="button" variant="secondary" className="shrink-0" onClick={submit}>
        Search
      </Button>
    </div>
  );
}
