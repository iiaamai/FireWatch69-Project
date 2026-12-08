import { useState } from 'react';

export function usePageSelection(rows, scopeKey, getId = (row) => row.id) {
  const [selection, setSelection] = useState({ scopeKey: '', ids: [] });
  const visibleIds = rows.map(getId);
  const selectedIds = selection.scopeKey === scopeKey
    ? selection.ids.filter((id) => visibleIds.includes(id))
    : [];
  const allSelected = visibleIds.length > 0 && visibleIds.every((id) => selectedIds.includes(id));
  const toggle = (id) => setSelection((current) => {
    const ids = current.scopeKey === scopeKey ? current.ids : [];
    return { scopeKey, ids: ids.includes(id) ? ids.filter((item) => item !== id) : [...ids, id] };
  });
  const toggleAll = () => setSelection({ scopeKey, ids: allSelected ? [] : visibleIds });
  const clear = () => setSelection({ scopeKey, ids: [] });
  return { selectedIds, allSelected, toggle, toggleAll, clear };
}
