import { useCallback, useEffect, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';

// Dialog routes retain list filters while supporting direct links and browser history.
export function useModalRoute(base, records, loadRecord) {
  const location = useLocation();
  const navigate = useNavigate();
  const parts = location.pathname.slice(base.length).split('/').filter(Boolean);
  const action = parts[0] === 'create' && parts.length === 1 ? 'create'
    : parts.length === 2 && ['edit', 'details'].includes(parts[1]) ? parts[1] : null;
  let id = null;
  if (action && action !== 'create') {
    try { id = decodeURIComponent(parts[0]); } catch { id = parts[0]; }
  }
  const [loaded, setLoaded] = useState(null);
  const record = records.find((item) => String(item.id) === id || String(item.recordId) === id)
    ?? (loaded?.id === id ? loaded.record : null);
  const [failure, setFailure] = useState(null);

  useEffect(() => {
    if (!id || record || !loadRecord) return undefined;
    let cancelled = false;
    loadRecord(id).then((result) => {
      if (!cancelled) {
        setLoaded({ id, record: result });
        if (!result) setFailure({ id, message: 'Record not found.' });
      }
    }).catch(() => {
      if (!cancelled) setFailure({ id, message: 'Unable to load this record.' });
    });
    return () => { cancelled = true; };
  }, [id, record, loadRecord]);

  const open = useCallback((nextAction, nextId) => {
    const suffix = nextAction === 'create' ? 'create' : `${encodeURIComponent(nextId)}/${nextAction}`;
    navigate(`${base}/${suffix}${location.search}`);
  }, [base, location.search, navigate]);
  const close = useCallback(() => {
    navigate(`${base}${location.search}`, { replace: true });
  }, [base, location.search, navigate]);
  return { action, id, record, open, close, error: failure?.id === id ? failure.message : id && !record && !loadRecord ? 'Record not found.' : null };
}

export async function findRouteRecord(id, fetchPage, key) {
  for (const view of ['active', 'archived']) {
    let page = 1;
    let totalPages = 1;
    do {
      const result = await fetchPage({ page, limit: 100, view });
      const found = result[key].find((item) => String(item.id) === id || String(item.recordId) === id);
      if (found) return found;
      totalPages = result.meta?.totalPages ?? 1;
      page += 1;
    } while (page <= totalPages);
  }
  return null;
}
