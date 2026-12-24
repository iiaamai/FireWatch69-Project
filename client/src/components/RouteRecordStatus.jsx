import { Dialog, DialogContent, DialogFooter, DialogHeader } from './Dialog.jsx';
import { Button } from './Button.jsx';
import { ReadSkeleton } from './ReadSkeleton.jsx';

export function RouteRecordStatus({ route }) {
  if (!route.id || route.record) return null;
  return <Dialog isOpen onClose={route.close} size="sm">
    <DialogHeader>Open record</DialogHeader>
    <DialogContent>
      {route.error ? <p role="alert">{route.error}</p> : <ReadSkeleton rows={3} />}
    </DialogContent>
    <DialogFooter>
      <div className="flex justify-end gap-2">
        {route.error && <Button variant="secondary" onClick={() => window.location.reload()}>Retry</Button>}
        <Button variant="secondary" onClick={route.close}>Close</Button>
      </div>
    </DialogFooter>
  </Dialog>;
}
