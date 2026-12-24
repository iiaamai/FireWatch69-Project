import { useEffect, useRef, useState } from 'react';
import { toUserFacingMessage } from '../utils/userFacingError.js';

export function useDialogMutation() {
  const active = useRef(false);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState('');
  useEffect(() => {
    if (!loading) return undefined;
    const blockEscape = (event) => {
      if (['Escape', 'Tab', 'Enter', ' '].includes(event.key)) {
        event.preventDefault();
        event.stopImmediatePropagation();
      }
    };
    document.addEventListener('keydown', blockEscape, true);
    return () => document.removeEventListener('keydown', blockEscape, true);
  }, [loading]);
  async function run(action) {
    if (active.current) return false;
    active.current = true;
    setLoading(true);
    setError('');
    try {
      await action();
      return true;
    } catch (err) {
      setError(toUserFacingMessage(err) || 'The operation failed. Please try again.');
      return false;
    } finally {
      active.current = false;
      setLoading(false);
    }
  }
  return { loading, error, run };
}

export function DialogMutationStatus({ loading, error }) {
  return <>
    {error && <p role="alert" className="px-5 py-2 text-sm text-alert-critical-text">{error}</p>}
    {loading && <div role="status" aria-live="polite" className="fixed inset-0 z-[70] flex items-center justify-center bg-neutral-surface/65">
      <div className="flex items-center gap-3 text-sm font-medium text-neutral-text">
        <span aria-hidden="true" className="h-5 w-5 animate-spin rounded-full border-2 border-neutral-border border-t-primary motion-reduce:animate-none" />
        Processing…
      </div>
    </div>}
  </>;
}
