import { useCallback, useMemo } from 'react';
import { useSearchParams } from 'react-router-dom';

function matchesDefault(value, defaultValue) {
  if (defaultValue === undefined) return value === '' || value == null;
  return value === defaultValue;
}

/**
 * Sync list filter + page state with URL query params. Omits params that match defaults.
 */
export function useListQueryParams(definitions) {
  const [searchParams, setSearchParams] = useSearchParams();

  const values = useMemo(() => {
    const out = {};
    for (const [name, def] of Object.entries(definitions)) {
      const raw = searchParams.get(def.key);
      if (raw == null || raw === '') {
        out[name] = def.default;
      } else if (def.parse) {
        out[name] = def.parse(raw);
      } else {
        out[name] = raw;
      }
    }
    return out;
  }, [searchParams, definitions]);

  const setFields = useCallback(
    (patch, navigateOptions) => {
      setSearchParams((prev) => {
        const next = new URLSearchParams(prev);
        for (const [name, def] of Object.entries(definitions)) {
          if (!(name in patch)) continue;
          const value = patch[name];
          if (matchesDefault(value, def.default)) {
            next.delete(def.key);
          } else {
            next.set(def.key, String(value));
          }
        }
        return next;
      }, navigateOptions);
    },
    [definitions, setSearchParams],
  );

  return [values, setFields];
}

export function parsePageParam(raw, defaultValue = 1) {
  const n = Number.parseInt(String(raw ?? ''), 10);
  return Number.isFinite(n) && n > 0 ? n : defaultValue;
}
