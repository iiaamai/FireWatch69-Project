export function ReadSkeleton({ rows = 4, className = '' }) {
  return <div role="status" aria-label="Loading content" className={`space-y-3 p-4 ${className}`}>
    <span className="sr-only">Loading content</span>
    {Array.from({ length: rows }, (_, i) => <div key={i} aria-hidden="true"
      className="h-4 animate-pulse rounded-md bg-neutral-border/60 motion-reduce:animate-none"
      style={{ width: `${[92, 75, 84, 62][i % 4]}%` }} />)}
  </div>;
}

export function TableSkeleton({ columns, rows = 5 }) {
  return Array.from({ length: rows }, (_, i) => <tr key={i} aria-hidden="true">
    {Array.from({ length: columns }, (_, j) => <td key={j} className="table-cell">
      <div className="h-4 w-3/4 min-w-10 animate-pulse rounded-md bg-neutral-border/60 motion-reduce:animate-none" />
    </td>)}
  </tr>);
}
