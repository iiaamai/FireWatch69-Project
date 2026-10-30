import { ChevronLeftIcon, ChevronRightIcon } from 'lucide-react';

export function TablePagination({
  page,
  totalPages,
  total,
  limit,
  rowLabel = 'rows',
  loading = false,
  onPrevious,
  onNext,
  className = '',
}) {
  const safeTotalPages = Math.max(1, totalPages ?? 1);
  const safePage = Math.min(Math.max(1, page ?? 1), safeTotalPages);

  return (
    <div
      className={`flex items-center justify-between border-t border-neutral-border px-4 py-3 text-sm ${className}`}
    >
      <span className="text-neutral-text-muted">
        Page {safePage} of {safeTotalPages} · {total ?? 0} {rowLabel}
        {limit ? ` · ${limit} per page` : null}
      </span>
      <div className="flex gap-2">
        <button
          type="button"
          disabled={safePage <= 1 || loading}
          onClick={onPrevious}
          className="inline-flex items-center gap-1 rounded-md border border-neutral-border px-2 py-1 disabled:opacity-40"
        >
          <ChevronLeftIcon className="h-4 w-4" aria-hidden="true" />
          Previous
        </button>
        <button
          type="button"
          disabled={safePage >= safeTotalPages || loading}
          onClick={onNext}
          className="inline-flex items-center gap-1 rounded-md border border-neutral-border px-2 py-1 disabled:opacity-40"
        >
          Next
          <ChevronRightIcon className="h-4 w-4" aria-hidden="true" />
        </button>
      </div>
    </div>
  );
}
