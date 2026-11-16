import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ConfirmDialog } from './ConfirmDialog.jsx';
import { onSessionExpired } from '../services/sessionEvents.js';

export function SessionExpiredDialog() {
  const navigate = useNavigate();
  const [open, setOpen] = useState(false);

  useEffect(() => onSessionExpired(() => setOpen(true)), []);

  return (
    <ConfirmDialog
      isOpen={open}
      onClose={() => {
        setOpen(false);
        navigate('/login', { replace: true });
      }}
      onConfirm={() => {
        setOpen(false);
        navigate('/login', { replace: true });
      }}
      title="Session expired"
      description="Your session expired. Sign in again."
      confirmLabel="Sign in"
    />
  );
}