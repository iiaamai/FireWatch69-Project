import { useRef, useState } from 'react';
import { MapPinIcon } from 'lucide-react';
import { LocationPickerDialog } from './LocationPickerDialog.jsx';

export function LocationPickerField({ label = 'Location', value, onChange, error, editableAddress = false }) {
  const [open, setOpen] = useState(false);
  const opener = useRef(null);
  function close() {
    setOpen(false);
    requestAnimationFrame(() => opener.current?.focus());
  }
  return (
    <div className="space-y-2">
      <span className="block text-sm font-medium text-neutral-text">{label}</span>
      {editableAddress && (
        <input aria-label="Address" className="w-full rounded-md border border-neutral-border bg-neutral-surface p-2 text-sm text-neutral-text"
          value={value?.address ?? ''} onChange={(e) => onChange({ ...value, address: e.target.value })} />
      )}
      <button ref={opener} type="button" className="flex w-full items-center gap-2 rounded-md border border-neutral-border p-2 text-left text-sm text-neutral-text hover:bg-neutral-bg"
        onClick={() => setOpen(true)}>
        <MapPinIcon className="h-4 w-4 shrink-0" />
        <span>{value?.coordinates ? 'Change map location' : 'Pick location on map'}</span>
      </button>
      {value?.coordinates && <p className="text-xs text-neutral-text-muted">{value.address || value.coordinates.join(', ')}</p>}
      {error && <p role="alert" className="text-xs text-alert-critical-text">{error}</p>}
      {open && <LocationPickerDialog initial={value} onCancel={close} onConfirm={(selection) => { onChange(selection); close(); }} />}
    </div>
  );
}
