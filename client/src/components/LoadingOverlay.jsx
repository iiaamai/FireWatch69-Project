import { useEffect, useState } from 'react';
import { createPortal } from 'react-dom';
import firewatchLogo from '../assets/brand/firewatch-logo.png';
import { subscribeApiLoading } from '../services/apiLoading.js';

function LoadingDots() {
  return (
    <span className="inline-flex w-[1.25rem] justify-start" aria-hidden="true">
      <span className="loading-dot loading-dot-1">.</span>
      <span className="loading-dot loading-dot-2">.</span>
      <span className="loading-dot loading-dot-3">.</span>
    </span>
  );
}

export function LoadingOverlay() {
  const [active, setActive] = useState(false);

  useEffect(() => subscribeApiLoading((count) => setActive(count > 0)), []);

  if (!active || typeof document === 'undefined') return null;

  return createPortal(
    <div
      className="fixed inset-0 z-[100] flex items-center justify-center p-4"
      role="dialog"
      aria-modal="true"
      aria-busy="true"
      aria-labelledby="fw69-loading-title"
    >
      <div className="absolute inset-0 bg-black/40" aria-hidden="true" />
      <div className="relative flex flex-col items-center gap-4 rounded-lg border border-neutral-border bg-neutral-surface px-10 py-8 shadow-lg">
        <div className="loading-logo-wiggle shrink-0">
          <img
            src={firewatchLogo}
            alt=""
            className="h-12 w-12 object-contain"
            width={48}
            height={48}
          />
        </div>
        <p id="fw69-loading-title" className="flex items-center text-sm font-semibold text-neutral-text" role="status" aria-live="polite">
          Loading
          <LoadingDots />
        </p>
      </div>
    </div>,
    document.body,
  );
}
