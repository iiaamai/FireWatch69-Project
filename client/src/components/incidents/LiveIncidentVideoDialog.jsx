import { Dialog, DialogContent, DialogHeader, DialogCloseButton } from '../Dialog.jsx';

export function LiveIncidentVideoDialog({ isOpen, onClose, children }) {
  return (
    <Dialog isOpen={isOpen} onClose={onClose} size="lg">
      <DialogHeader>Live Incident Video</DialogHeader>
      <DialogCloseButton onClose={onClose} />
      <DialogContent>{children}</DialogContent>
    </Dialog>
  );
}
