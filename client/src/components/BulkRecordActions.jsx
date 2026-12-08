import { useState } from 'react';
import { Button } from './Button.jsx';
import { Checkbox } from './Checkbox.jsx';
import { ConfirmDialog } from './ConfirmDialog.jsx';
import { useToast } from './ToastProvider.jsx';
import { toUserFacingMessage } from '../utils/userFacingError.js';

export function BulkRecordActions({ selection, entity, archived, onApply, onComplete }) {
  const { addToast } = useToast();
  const [confirmOpen, setConfirmOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const action = archived ? 'purge' : 'archive';
  const verb = archived ? 'Permanently delete' : 'Archive';
  const count = selection.selectedIds.length;

  const run = async () => {
    if (!count || busy) return;
    setBusy(true);
    try {
      const result = await onApply(entity, action, selection.selectedIds);
      const succeeded = result.succeeded?.length ?? 0;
      const failed = result.failed?.length ?? 0;
      if (succeeded) addToast({ type: 'success', message: `${verb} completed for ${succeeded} record${succeeded === 1 ? '' : 's'}.` });
      if (failed) addToast({ type: 'error', message: `${failed} record${failed === 1 ? '' : 's'} could not be ${archived ? 'deleted' : 'archived'}: ${result.failed[0].message}` });
      selection.clear();
      onComplete?.();
    } catch (error) {
      addToast({ type: 'error', message: toUserFacingMessage(error) || `${verb} failed.` });
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <div className="mb-3 flex flex-wrap items-center gap-3 rounded-md border border-neutral-border bg-neutral-surface px-3 py-2">
        <Checkbox label="Select all on this page" checked={selection.allSelected} onChange={selection.toggleAll} />
        <span className="text-xs text-neutral-text-muted">{count} selected</span>
        <Button size="small" variant={archived ? 'destructive' : 'secondary'} disabled={!count || busy} onClick={() => setConfirmOpen(true)}>
          {verb} selected
        </Button>
      </div>
      <ConfirmDialog
        isOpen={confirmOpen}
        onClose={() => setConfirmOpen(false)}
        onConfirm={run}
        title={`${verb} ${count} selected record${count === 1 ? '' : 's'}?`}
        description={archived
          ? 'This permanently removes the selected archived records and their linked data. This cannot be undone.'
          : 'The selected records will move to the Archived tab. Active incident assignments may be cancelled.'}
        confirmLabel={verb}
        destructive
        acknowledgement={archived ? 'I understand these records cannot be restored.' : undefined}
      />
    </>
  );
}
