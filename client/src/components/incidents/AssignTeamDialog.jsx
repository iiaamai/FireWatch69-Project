import { useState } from 'react';
import { Dialog, DialogContent, DialogFooter, DialogHeader } from '../Dialog.jsx';
import { Button } from '../Button.jsx';
import { StatusPill } from '../StatusPill.jsx';
import { teamStatusMeta } from '../../utils/status.js';
import { buildRoute, formatMeters, routeLength } from '../../utils/geo.js';
import { DialogMutationStatus, useDialogMutation } from '../DialogMutation.jsx';

export function AssignTeamDialog({ isOpen, onClose, incident, teams, onAssign }) {
  return (
    <Dialog isOpen={isOpen} onClose={onClose} size="md">
      {isOpen ? (
        <AssignTeamFields incident={incident} teams={teams} onAssign={onAssign} onClose={onClose} />
      ) : null}
    </Dialog>
  );
}

function AssignTeamFields({ incident, teams, onAssign, onClose }) {
  const mutation = useDialogMutation();
  const assignedIds = incident.assignedTeamIds ?? (incident.assignedTeamId ? [incident.assignedTeamId] : []);
  const [selected, setSelected] = useState(assignedIds);

  const ranked = teams
    .map((t) => {
      const len = routeLength(buildRoute(t.position, incident.position), t.position);
      return { team: t, len, eta: Math.max(1, Math.ceil(len / 100)) };
    })
    .sort((a, b) => {
      const rank = (t) => (t.status === 'available' ? 0 : t.status === 'unavailable' ? 2 : 1);
      return rank(a.team) - rank(b.team) || a.len - b.len;
    });

  return (
    <>
      <DialogHeader>{assignedIds.length ? 'Assign reinforcement teams' : 'Assign response teams'}</DialogHeader>
      <DialogMutationStatus {...mutation} />
      <DialogContent>
        <p className="mb-3 text-sm text-neutral-text-muted">
          {incident.incidentCode} · {incident.location}. A team can only serve one active incident; this incident can have multiple teams.
        </p>
        <fieldset>
          <legend className="sr-only">Select a team</legend>
          <ul className="max-h-[50vh] space-y-2 overflow-y-auto">
            {ranked.map(({ team, len, eta }) => {
              const disabled = team.status === 'unavailable';
              const current = assignedIds.includes(team.id);
              const busy = !disabled && Boolean(team.assignedIncidentId) && team.assignedIncidentId !== incident.id;
              return (
                <li key={team.id}>
                  <label
                    className={`flex cursor-pointer items-center gap-3 rounded-md border p-3 ${
                      selected.includes(team.id) ? 'border-neutral-active ring-1 ring-neutral-active' : 'border-neutral-border'
                    } ${disabled || current || busy ? 'cursor-not-allowed opacity-50' : 'hover:bg-neutral-bg'}`}
                  >
                    <input
                      type="checkbox"
                      value={team.id}
                      disabled={disabled || current || busy}
                      checked={selected.includes(team.id)}
                      onChange={(event) => setSelected((items) => event.target.checked ? [...items, team.id] : items.filter((id) => id !== team.id))}
                      className="h-4 w-4 accent-neutral-active"
                    />
                    <div className="min-w-0 flex-1">
                      <p className="text-sm font-semibold text-neutral-text">
                        {team.name} {current && <span className="ml-1 font-mono text-[10px] text-neutral-text-muted">(CURRENT)</span>}
                      </p>
                      <p className="truncate text-xs text-neutral-text-muted">
                        {team.department} · {team.members.length} members
                      </p>
                      {busy && <p className="mt-0.5 text-xs text-alert-medium-text">Already assigned to another active incident</p>}
                    </div>
                    <div className="text-right">
                      <StatusPill meta={teamStatusMeta[team.status]} />
                      {!disabled && (
                        <p className="mt-1 font-mono text-[11px] text-neutral-text-muted">
                          {formatMeters(len)} · ~{eta} min
                        </p>
                      )}
                    </div>
                  </label>
                </li>
              );
            })}
          </ul>
        </fieldset>
      </DialogContent>
      <DialogFooter>
        <div className="flex w-full justify-end gap-2">
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
          <Button
            disabled={!selected.some((id) => !assignedIds.includes(id))}
            onClick={async () => {
              const additions = selected.filter((id) => !assignedIds.includes(id));
              if (additions.length && await mutation.run(() => onAssign(additions))) onClose();
            }}
          >
            {assignedIds.length ? 'Assign reinforcement teams' : 'Assign selected teams'}
          </Button>
        </div>
      </DialogFooter>
    </>
  );
}
