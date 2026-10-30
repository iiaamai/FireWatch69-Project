import { StatusPill } from '../StatusPill.jsx';
import { CapacityBar } from './CapacityBar.jsx';
import { TablePagination } from '../TablePagination.jsx';
import { centerStatusMeta } from '../../utils/status.js';
import { TABLE_PAGE_SIZE } from '../../constants/pagination.js';
import { distance, formatMeters } from '../../utils/geo.js';
import { cn } from '../../utils/cn.js';

export function CenterAvailabilityList({ centers, incidents, onOpen, pagination, maxHeight = null, className = '' }) {
  const nearest = (c) => (incidents.length ? Math.min(...incidents.map((i) => distance(i.position, c.position))) : null);
  const sorted = [...centers].sort((a, b) => b.capacity - b.occupants - (a.capacity - a.occupants));
  const totalFree = centers.filter((c) => c.status !== 'unavailable').reduce((s, c) => s + Math.max(0, c.capacity - c.occupants), 0);

  return (
    <section
      className={cn('panel flex min-h-0 flex-col p-4', className)}
      style={maxHeight != null ? { height: maxHeight, maxHeight } : undefined}
      aria-labelledby="centers-title"
    >
      <div className="mb-1 flex shrink-0 items-center justify-between">
        <h2 id="centers-title" className="text-sm font-bold text-neutral-text">
          Evacuation Centers
        </h2>
        <button type="button" onClick={onOpen} className="text-xs font-semibold text-neutral-text-muted hover:underline">
          Manage
        </button>
      </div>
      <p className="mb-3 shrink-0 text-xs text-neutral-text-muted">
        <span className="font-semibold text-neutral-text">{totalFree}</span> spaces available across {centers.length} centers
      </p>
      <ul className="min-h-0 flex-1 space-y-3 overflow-y-auto overscroll-contain">
        {sorted.map((c) => {
          const d = nearest(c);
          return (
            <li key={c.id} className="rounded-md border border-neutral-border p-3">
              <div className="flex items-start justify-between gap-2">
                <div className="min-w-0">
                  <p className="truncate text-sm font-semibold text-neutral-text">{c.name}</p>
                  <p className="font-mono text-[11px] text-neutral-text-muted">{d !== null ? `${formatMeters(d)} from nearest fire` : 'No active fires'}</p>
                </div>
                <StatusPill meta={centerStatusMeta[c.status]} />
              </div>
              <CapacityBar occupants={c.occupants} capacity={c.capacity} className="mt-2" />
            </li>
          );
        })}
      </ul>
      {pagination ? (
        <TablePagination
          className="mt-3 shrink-0 rounded-md border border-neutral-border"
          page={pagination.page}
          totalPages={pagination.totalPages}
          total={pagination.total}
          limit={TABLE_PAGE_SIZE}
          rowLabel="centers"
          onPrevious={pagination.onPrevious}
          onNext={pagination.onNext}
        />
      ) : null}
    </section>
  );
}
