import { useState } from 'react';
import { Dialog, DialogContent, DialogFooter, DialogHeader } from '../Dialog.jsx';
import { Button } from '../Button.jsx';
import { Input } from '../Input.jsx';
import { Select } from '../Select.jsx';
import { LocationPickerField } from '../location/LocationPickerField.jsx';
import { lngLatToMapPosition } from '../../data/seed/geo.js';
import { severityMeta } from '../../utils/status.js';
import { DialogMutationStatus, useDialogMutation } from '../DialogMutation.jsx';

export function CreateIncidentDialog({ isOpen, onClose, teamNames, nextNumber, onCreate }) {
  return (
    <Dialog isOpen={isOpen} onClose={onClose} size="wide">
      {isOpen ? (
        <CreateIncidentFields key="create" teamNames={teamNames} nextNumber={nextNumber} onCreate={onCreate} onClose={onClose} />
      ) : null}
    </Dialog>
  );
}

function CreateIncidentFields({ teamNames, nextNumber, onCreate, onClose }) {
  const mutation = useDialogMutation();
  const [date, setDate] = useState('2026-09-29T08:00');
  const [severity, setSeverity] = useState('moderate');
  const [team, setTeam] = useState('');
  const [response, setResponse] = useState('');
  const [resolution, setResolution] = useState('');
  const [finalStatus, setFinalStatus] = useState('resolved');
  const [cause, setCause] = useState('');
  const [location, setLocation] = useState(null);
  const point = location?.coordinates ? lngLatToMapPosition(location.coordinates) : null;
  const [errors, setErrors] = useState({});

  const submit = async () => {
    const e = {};
    if (!date) e.date = 'Date and time are required.';
    if (!point) e.point = 'Pick the incident location.';
    if (!team) e.team = 'Select the responding team.';
    if (!(Number(response) > 0)) e.response = 'Enter minutes (> 0).';
    if (!(Number(resolution) > 0)) e.resolution = 'Enter minutes (> 0).';
    setErrors(e);
    if (Object.keys(e).length || !point) return;
    const saved = await mutation.run(() => onCreate({
      id: `FW69-2026-${String(nextNumber).padStart(4, '0')}`,
      date: `${date}:00`,
      location: location.address || location.coordinates.join(', '),
      severity,
      responseTimeMin: Number(response),
      resolutionTimeMin: Number(resolution),
      teamName: team,
      finalStatus,
      position: point,
      verifiedMedia: 0,
      cause: cause.trim() || 'Under investigation',
    }));
    if (saved) onClose();
  };

  return (
    <>
      <DialogHeader>Create fire incident record</DialogHeader>
      <DialogMutationStatus {...mutation} />
      <DialogContent>
        <div className="grid grid-cols-1 items-start gap-6 lg:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
          <div className="grid min-w-0 grid-cols-1 gap-4 sm:grid-cols-2">
            <div className="sm:col-span-2">
            <Input label="Date & time reported" type="datetime-local" value={date} onChange={(e) => setDate(e.target.value)} error={errors.date} />
            </div>
              <Select label="Fire severity" value={severity} onChange={(v) => setSeverity(v)} options={Object.keys(severityMeta).map((s) => ({ value: s, label: severityMeta[s].label }))} />
              <Select
                label="Final status"
                value={finalStatus}
                onChange={(v) => setFinalStatus(v)}
                options={[
                  { value: 'resolved', label: 'Resolved' },
                  { value: 'contained', label: 'Contained' },
                  { value: 'false_alarm', label: 'False alarm' },
                ]}
              />
            <div className="sm:col-span-2">
            <Select label="Response team" required value={team} onChange={(v) => setTeam(v)} error={errors.team} options={teamNames.map((t) => ({ value: t, label: t }))} />
            </div>
              <Input label="Response time (min)" type="number" min={1} value={response} onChange={(e) => setResponse(e.target.value)} error={errors.response} />
              <Input label="Resolution time (min)" type="number" min={1} value={resolution} onChange={(e) => setResolution(e.target.value)} error={errors.resolution} />
            <div className="sm:col-span-2">
            <Input label="Cause" value={cause} onChange={(e) => setCause(e.target.value)} placeholder="e.g. Electrical overload" />
            </div>
          </div>
          <div className="min-w-0 rounded-lg border border-neutral-border bg-neutral-bg p-4">
            <LocationPickerField label="Incident location" value={location} onChange={setLocation} error={errors.point} />
          </div>
        </div>
      </DialogContent>
      <DialogFooter>
        <div className="flex w-full justify-end gap-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button onClick={submit}>Create record</Button>
        </div>
      </DialogFooter>
    </>
  );
}
