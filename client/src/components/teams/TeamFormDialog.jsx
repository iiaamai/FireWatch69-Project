import { useEffect, useMemo, useState } from 'react';
import { CrownIcon, PlusIcon, TrashIcon, UserRoundIcon } from 'lucide-react';
import { Dialog, DialogContent, DialogFooter, DialogHeader } from '../Dialog.jsx';
import { Button } from '../Button.jsx';
import { Input } from '../Input.jsx';
import { Select } from '../Select.jsx';
import { Avatar } from '../Avatar.jsx';
import { DialogMutationStatus, useDialogMutation } from '../DialogMutation.jsx';
import { personnelPool } from '../../data/teams.js';
import { teamStatusMeta } from '../../utils/status.js';
import { fetchTeamResponderOptions } from '../../services/teamService.js';
import { fetchTeamResponderDetails } from '../../services/teamService.js';
import { updateUserApi } from '../../services/userService.js';
import { mapUiUserToUpdatePayload } from '../../utils/userApiMap.js';
import { UserFormDialog } from '../users/UserFormDialog.jsx';

const MAX_TEAM_MEMBERS = 5;

const departments = [
  'BFP Manila – Tondo Fire Sub-Station',
  'BFP Manila – Moriones Station',
  'BFP Manila – Special Rescue Unit',
  'Barangay 69 BDRRMC',
];

function empty() {
  return { name: '', callsign: '', department: '', vehicle: '', contact: '', leader: '', members: [], status: 'available' };
}

export function TeamFormDialog({ isOpen, onClose, team, existingTeams, onSave, useMockData, canEditResponders }) {
  return (
    <Dialog isOpen={isOpen} onClose={onClose} size="xl">
      {isOpen ? (
        <TeamFormFields key={team?.id ?? 'new'} team={team} existingTeams={existingTeams} onSave={onSave} onClose={onClose} useMockData={useMockData} canEditResponders={canEditResponders} />
      ) : null}
    </Dialog>
  );
}

function TeamFormFields({ team, existingTeams, onSave, onClose, useMockData, canEditResponders }) {
  const mutation = useDialogMutation();
  const [responders, setResponders] = useState(() => useMockData ? personnelPool.map((name) => ({ id: name, name, email: '' })) : []);
  const [respondersLoading, setRespondersLoading] = useState(!useMockData);
  const [respondersError, setRespondersError] = useState('');
  const [addingMember, setAddingMember] = useState(false);
  const [memberDetail, setMemberDetail] = useState(null);
  const [memberDetailLoading, setMemberDetailLoading] = useState(false);
  const [memberDetailName, setMemberDetailName] = useState('');
  const [memberDetailError, setMemberDetailError] = useState('');
  const [form, setForm] = useState(
    team
      ? { name: team.name, callsign: team.callsign, department: team.department, vehicle: team.vehicle, contact: team.contact, leader: (team.members.some((m) => m.id === team.leaderId) ? team.leaderId : team.members.find((m) => m.name === team.leader || m.id === team.leaderUser?.id)?.id) ?? '', members: team.members.map((m) => m.id), status: team.status }
      : empty(),
  );
  const [errors, setErrors] = useState({});

  useEffect(() => {
    if (useMockData) return undefined;
    let cancelled = false;
    fetchTeamResponderOptions()
      .then((result) => { if (!cancelled) setResponders(result); })
      .catch(() => { if (!cancelled) setRespondersError('Unable to load responder accounts. Try closing and reopening this dialog.'); })
      .finally(() => { if (!cancelled) setRespondersLoading(false); });
    return () => { cancelled = true; };
  }, [useMockData]);

  const roster = useMemo(() => {
    const known = new Map((team?.members ?? []).map((member) => [member.id, {
      id: member.id, name: member.name, email: member.email ?? '',
    }]));
    responders.forEach((person) => known.set(person.id, person));
    return form.members.map((id) => known.get(id) ?? { id, name: 'Responder', email: '' });
  }, [form.members, responders, team?.members]);

  const submit = async () => {
    const e = {};
    if (!form.name.trim()) e.name = 'Team name is required.';
    else if (existingTeams.some((t) => t.name.toLowerCase() === form.name.trim().toLowerCase() && t.id !== team?.id)) e.name = 'A team with this name already exists.';
    if (!form.callsign.trim()) e.callsign = 'Callsign is required.';
    if (!form.department) e.department = 'Select a department.';
    if (form.members.length < 2) e.members = 'Assign at least 2 members.';
    if (form.members.length > MAX_TEAM_MEMBERS) e.members = 'A team can have at most 5 responders.';
    if (!form.leader) e.leader = 'Assign a team leader.';
    else if (!form.members.includes(form.leader)) e.leader = 'Assign a new team leader from the current roster.';
    if (!/^[0-9 +]{7,}$/.test(form.contact.trim())) e.contact = 'Enter a valid contact number.';
    setErrors(e);
    if (Object.keys(e).length) return;
    const base = team ?? {
      id: `T-${Date.now().toString(36).toUpperCase()}`,
      name: '',
      callsign: '',
      department: '',
      leader: '',
      members: [],
      status: 'available',
      position: { x: 300, y: 250 },
      route: [],
      assignedIncidentId: null,
      etaMin: null,
      lastGps: new Date().toISOString(),
      contact: '',
      vehicle: '',
      station: { x: 300, y: 250 },
    };
    const saved = await mutation.run(() => onSave({
      ...base,
      name: form.name.trim(),
      callsign: form.callsign.trim().toUpperCase(),
      department: form.department,
      vehicle: form.vehicle.trim(),
      contact: form.contact.trim(),
      leader: form.leader,
      status: form.status,
      members: roster.map((person) => ({
        id: person.id,
        name: person.name,
        email: person.email ?? '',
        role: person.id === form.leader ? 'Team Leader' : 'Member',
      })),
    }));
    if (saved) onClose();
  };

  const set = (k, v) => setForm((f) => ({ ...f, [k]: v }));
  const addMember = (id) => {
    if (!id || form.members.length >= MAX_TEAM_MEMBERS) return;
    set('members', [...form.members, id]);
    setAddingMember(false);
    setErrors((current) => ({ ...current, members: undefined }));
  };
  const removeMember = (id) => {
    setForm((current) => ({ ...current, members: current.members.filter((memberId) => memberId !== id), ...(current.leader === id ? { leader: '' } : {}) }));
  };
  const openMemberDetails = async (person) => {
    setMemberDetailError('');
    setMemberDetailName(person.name);
    if (useMockData) {
      setMemberDetail({ id: person.id, name: person.name, email: person.email, role: 'Responder', status: 'active' });
      return;
    }
    setMemberDetailLoading(true);
    try {
      setMemberDetail(await fetchTeamResponderDetails(person.id));
    } catch {
      setMemberDetailError('Unable to load responder details. Please try again.');
    } finally {
      setMemberDetailLoading(false);
      setMemberDetailName('');
    }
  };
  const saveMemberDetails = async (updatedUser) => {
    const saved = await updateUserApi(updatedUser.id, mapUiUserToUpdatePayload(updatedUser, updatedUser.password));
    setResponders((current) => current.map((person) => person.id === saved.id ? saved : person));
    setMemberDetail(saved);
    return true;
  };

  return (
    <>
      <DialogHeader>{team ? `Edit ${team.name}` : 'Create response team'}</DialogHeader>
      <DialogMutationStatus {...mutation} />
      <DialogContent>
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
          <Input label="Team name" value={form.name} onChange={(e) => set('name', e.target.value)} error={errors.name} placeholder="e.g. Engine 8" />
          <Input label="Callsign" value={form.callsign} onChange={(e) => set('callsign', e.target.value)} error={errors.callsign} placeholder="e.g. ENG-8" />
          <div className="sm:col-span-2">
            <Select label="Department" required value={form.department} onChange={(v) => set('department', v)} error={errors.department} options={departments.map((d) => ({ value: d, label: d }))} />
          </div>
          <Input label="Vehicle" value={form.vehicle} onChange={(e) => set('vehicle', e.target.value)} placeholder="e.g. Fire Truck BFP-TN-08" />
          <Input label="Contact number" value={form.contact} onChange={(e) => set('contact', e.target.value)} error={errors.contact} placeholder="0917 000 0000" />
          <div className="sm:col-span-2">
            {errors.members && <p className="mb-1 text-xs text-alert-critical-text">{errors.members}</p>}
          </div>
          <section className="sm:col-span-2" aria-labelledby="team-roster-heading">
            <div className="mb-2 flex items-baseline justify-between gap-3">
              <h3 id="team-roster-heading" className="text-sm font-semibold text-neutral-text">Team roster</h3>
              <span className="text-xs text-neutral-text-muted">{form.members.length} of {MAX_TEAM_MEMBERS} responders</span>
            </div>
            {form.members.length ? (
              <ul className="grid grid-cols-1 gap-2 sm:grid-cols-2 lg:grid-cols-3">
                {roster.map((person) => {
                  const isLeader = person.id === form.leader;
                  return (
                    <li key={person.id} className="flex min-w-0 items-center gap-2 rounded-md border border-neutral-border bg-neutral-bg/50 p-2">
                      <button type="button" onClick={() => openMemberDetails(person)} className="flex min-w-0 flex-1 cursor-pointer items-center gap-3 rounded-md p-1 text-left hover:bg-neutral-surface focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-neutral-border" aria-label={`View details for ${person.name}`}>
                        <Avatar name={person.name} alt={person.name} size="md" />
                        <div className="min-w-0 flex-1">
                          <p className="truncate text-sm font-medium text-neutral-text">{person.name}</p>
                          <p className="truncate text-xs text-neutral-text-muted">{person.email || 'Email not provided'}</p>
                          <p className="text-xs text-neutral-text-muted">{isLeader ? 'Team leader' : 'Responder'}</p>
                        </div>
                        {isLeader && <span className="inline-flex shrink-0 items-center gap-1 rounded-full border border-neutral-border bg-neutral-surface px-2 py-1 text-xs font-semibold text-neutral-text"><CrownIcon className="h-3.5 w-3.5" aria-hidden="true" /> Leader</span>}
                      </button>
                      <Button type="button" variant="tertiary" size="small" iconOnly={<TrashIcon className="h-4 w-4" />} aria-label={`Remove ${person.name}`} onClick={() => removeMember(person.id)} />
                    </li>
                  );
                })}
                {form.members.length < MAX_TEAM_MEMBERS && (
                  <li>
                    {addingMember ? (
                      <div className="flex items-end gap-2">
                        <Select
                          label="Add responder"
                          value=""
                          onChange={addMember}
                          options={responders.filter((person) => !form.members.includes(person.id)).map((person) => ({ value: person.id, label: `${person.name} · ${person.email || 'Email not provided'}` }))}
                          placeholder={respondersLoading ? 'Loading responders…' : 'Choose responder'}
                          searchable
                          disabled={respondersLoading || Boolean(respondersError)}
                        />
                        <Button type="button" variant="secondary" size="small" onClick={() => setAddingMember(false)}>
                          Cancel
                        </Button>
                      </div>
                    ) : (
                      <button type="button" onClick={() => setAddingMember(true)} className="flex min-h-[72px] w-full items-center justify-center gap-2 rounded-md border border-dashed border-neutral-border px-3 py-4 text-sm font-medium text-neutral-text-muted hover:bg-neutral-bg focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-neutral-border">
                        <PlusIcon className="h-4 w-4" aria-hidden="true" /> Add responder
                      </button>
                    )}
                  </li>
                )}
              </ul>
            ) : (
              <div className="flex items-center gap-2 rounded-md border border-dashed border-neutral-border px-3 py-4 text-sm text-neutral-text-muted">
                <UserRoundIcon className="h-4 w-4" aria-hidden="true" />
                Choose responders above to build the roster.
              </div>
            )}
            {respondersError && <p className="mt-2 text-xs text-alert-critical-text" role="alert">{respondersError}</p>}
            {memberDetailLoading && <p className="mt-2 text-xs text-neutral-text-muted" role="status">Loading {memberDetailName}…</p>}
            {memberDetailError && <p className="mt-2 text-xs text-alert-critical-text" role="alert">{memberDetailError}</p>}
          </section>
          <Select
            key={`leader-${form.members.join('|')}`}
            label="Team leader"
            required
            value={form.leader}
            onChange={(v) => set('leader', v)}
            error={errors.leader}
            options={roster.map((m) => ({ value: m.id, label: m.name }))}
            placeholder={form.members.length ? 'Select leader' : 'Add members first'}
            disabled={!form.members.length}
          />
          <Select
            label="Availability"
            value={form.status}
            onChange={(v) => set('status', v)}
            options={['available', 'unavailable'].concat(team && !['available', 'unavailable'].includes(team.status) ? [team.status] : []).map((s) => ({ value: s, label: teamStatusMeta[s].label }))}
          />
        </div>
      </DialogContent>
      <DialogFooter>
        <div className="flex w-full justify-end gap-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button onClick={submit}>{team ? 'Save changes' : 'Create team'}</Button>
        </div>
      </DialogFooter>
      <UserFormDialog
        isOpen={Boolean(memberDetail) && !memberDetailLoading}
        onClose={() => setMemberDetail(null)}
        user={memberDetail}
        existing={responders}
        readOnly={!canEditResponders}
        onSave={saveMemberDetails}
      />
    </>
  );
}
