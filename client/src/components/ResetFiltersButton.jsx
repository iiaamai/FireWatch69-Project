import { RotateCcwIcon } from 'lucide-react';
import { Button } from './Button.jsx';

export function listFilterResetPatch(definitions, preserveKeys = ['view']) {
  const patch = {};
  for (const [name, def] of Object.entries(definitions)) {
    if (preserveKeys.includes(name)) continue;
    patch[name] = def.default;
  }
  return patch;
}

export function ResetFiltersButton({ onClick, className = '' }) {
  return (
    <Button type="button" variant="secondary" className={className} leftIcon={<RotateCcwIcon className="h-4 w-4" />} onClick={onClick}>
      Reset
    </Button>
  );
}
