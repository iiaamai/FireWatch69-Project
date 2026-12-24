/* eslint-disable react-refresh/only-export-components */
import { useRef, useState } from 'react';
import { CameraIcon } from 'lucide-react';
import { Dialog, DialogContent, DialogFooter, DialogHeader } from '../Dialog.jsx';
import { Button } from '../Button.jsx';
import { Input } from '../Input.jsx';
import { Select } from '../Select.jsx';
import { Avatar } from '../Avatar.jsx';
import { PasswordRequirements } from '../PasswordRequirements.jsx';
import { LocationPickerField } from '../location/LocationPickerField.jsx';
import { DialogMutationStatus, useDialogMutation } from '../DialogMutation.jsx';
import { nowIso } from '../../utils/time.js';
import { passwordFormReady, passwordPolicyError } from '../../utils/password.js';

export const roles = ['System admin', 'Barangay official', 'Responder', 'Registered resident'];

const DEPARTMENT_OPTIONAL_ROLES = new Set(['System admin', 'Registered resident']);

function departmentRequiredForRole(roleLabel) {
  return !DEPARTMENT_OPTIONAL_ROLES.has(roleLabel);
}

export function UserFormDialog({ isOpen, onClose, user, existing, onSave, readOnly = false }) {
  return (
    <Dialog isOpen={isOpen} onClose={onClose} size="md">
      {isOpen && readOnly && user ? (
        <>
          <DialogHeader>{user.name}</DialogHeader>
          <DialogContent>
            <div className="mb-4 flex items-center gap-3">
              <Avatar name={user.name} alt={user.name} src={user.avatar} size="lg" />
              <div><p className="font-semibold text-neutral-text">Responder profile</p><p className="text-sm text-neutral-text-muted">Read-only account details</p></div>
            </div>
            <dl className="grid grid-cols-1 gap-3 sm:grid-cols-2">
              {[['Email', user.email], ['Phone', user.phone], ['Department', user.department], ['Role', user.role], ['Account status', user.status], ['Home address', user.homeAddress]].map(([label, value]) => (
                <div key={label} className="rounded-md border border-neutral-border p-3">
                  <dt className="eyebrow">{label}</dt>
                  <dd className="mt-1 break-words text-sm text-neutral-text">{value || 'Not provided'}</dd>
                </div>
              ))}
            </dl>
          </DialogContent>
          <DialogFooter><div className="flex justify-end"><Button variant="secondary" onClick={onClose}>Close</Button></div></DialogFooter>
        </>
      ) : isOpen ? (
        <UserFormFields key={user?.id ?? 'new'} user={user} existing={existing} onSave={onSave} onClose={onClose} />
      ) : null}
    </Dialog>
  );
}

function UserFormFields({ user, existing, onSave, onClose }) {
  const mutation = useDialogMutation();
  const fileRef = useRef(null);
  const [name, setName] = useState(user?.name ?? '');
  const [email, setEmail] = useState(user?.email ?? '');
  const [phone, setPhone] = useState(user?.phone ?? '');
  const [location, setLocation] = useState({ address: user?.homeAddress ?? '', coordinates: null });
  const [role, setRole] = useState(user?.role ?? 'Barangay official');
  const [department, setDepartment] = useState(user?.department ?? '');
  const [status, setStatus] = useState(user?.status ?? 'pending');
  const [avatar, setAvatar] = useState(user?.avatar);
  const [password, setPassword] = useState('');
  const [errors, setErrors] = useState({});

  const departmentRequired = departmentRequiredForRole(role);

  const passwordFieldActive = Boolean(password.trim());
  const passwordValid = !passwordFieldActive ? !user : passwordFormReady(password.trim());
  const canSubmitUser =
    name.trim() &&
    /^\S+@\S+\.\S+$/.test(email) &&
    (!departmentRequired || department.trim()) &&
    (user ? !passwordFieldActive || passwordValid : passwordValid);

  const submit = async () => {
    const e = {};
    if (!name.trim()) e.name = 'Full name is required.';
    if (!/^\S+@\S+\.\S+$/.test(email)) e.email = 'Enter a valid email address.';
    else if (existing.some((u) => u.email.toLowerCase() === email.toLowerCase() && u.id !== user?.id)) e.email = 'This email is already in use.';
    if (departmentRequired && !department.trim()) e.department = 'Department is required for this role.';
    if (!user && !passwordFormReady(password.trim())) {
      e.password = passwordPolicyError(password) ?? 'Password must meet all requirements.';
    }
    if (user && passwordFieldActive && !passwordFormReady(password.trim())) {
      e.password = passwordPolicyError(password) ?? 'Password must meet all requirements.';
    }
    setErrors(e);
    if (Object.keys(e).length) return;
    const saved = await mutation.run(() => onSave({
      id: user?.id ?? `U-${Date.now().toString(36).toUpperCase()}`,
      name: name.trim(),
      email: email.trim(),
      phone: phone.trim(),
      homeAddress: location.address.trim(),
      role,
      department: department.trim(),
      status,
      avatar,
      lastActivity: user?.lastActivity ?? nowIso(),
      password: user ? password.trim() || undefined : password.trim(),
    }));
    if (saved) onClose();
  };

  return (
    <>
      <DialogHeader>{user ? `Edit ${user.name}` : 'Create user'}</DialogHeader>
      <DialogMutationStatus {...mutation} />
      <DialogContent>
        <div className="space-y-4">
          <div className="flex items-center gap-4">
            <Avatar name={name || 'New user'} alt={name || 'New user'} src={avatar} size="lg" />
            <div className="flex gap-2">
              <Button size="small" variant="secondary" leftIcon={<CameraIcon className="h-3.5 w-3.5" />} onClick={() => fileRef.current?.click()}>
                {avatar ? 'Change photo' : 'Upload photo'}
              </Button>
              {avatar && <Button size="small" variant="tertiary" onClick={() => setAvatar(undefined)}>Remove</Button>}
              <input
                ref={fileRef}
                type="file"
                accept="image/*"
                className="sr-only"
                aria-label="Profile photo"
                onChange={(e) => {
                  const f = e.target.files?.[0];
                  if (f) setAvatar(URL.createObjectURL(f));
                  e.target.value = '';
                }}
              />
            </div>
          </div>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
            <Input label="Full name" value={name} onChange={(e) => setName(e.target.value)} error={errors.name} />
            <Input label="Email" type="email" value={email} onChange={(e) => setEmail(e.target.value)} error={errors.email} />
            <Input label="Phone" value={phone} onChange={(e) => setPhone(e.target.value)} />
            <Input
              label="Department"
              value={department}
              onChange={(e) => setDepartment(e.target.value)}
              error={errors.department}
              helperText={departmentRequired ? undefined : 'Optional for system admin and registered resident accounts.'}
            />
            <Select label="Role" value={role} onChange={(v) => setRole(v)} options={roles.map((r) => ({ value: r, label: r }))} />
            <Select
              label="Account status"
              value={status}
              onChange={(v) => setStatus(v)}
              options={[
                { value: 'active', label: 'Active' },
                { value: 'pending', label: 'Pending' },
                { value: 'suspended', label: 'Suspended' },
              ]}
            />
            <div className="sm:col-span-2">
              <LocationPickerField label="Home address" value={location} onChange={setLocation} editableAddress />
            </div>
            {!user && (
              <div className="sm:col-span-2">
                <Input
                  label="Temporary password"
                  type="password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  error={errors.password}
                  autoComplete="new-password"
                />
                <PasswordRequirements password={password} className="mt-2" />
              </div>
            )}
            {user && (
              <div className="sm:col-span-2">
                <Input
                  label="New password (optional)"
                  type="password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  error={errors.password}
                  autoComplete="new-password"
                />
                <PasswordRequirements password={password} className="mt-2" />
              </div>
            )}
          </div>
        </div>
      </DialogContent>
      <DialogFooter>
        <div className="flex w-full justify-end gap-2">
          <Button variant="secondary" onClick={onClose}>Cancel</Button>
          <Button onClick={submit} disabled={!canSubmitUser}>{user ? 'Save changes' : 'Create user'}</Button>
        </div>
      </DialogFooter>
    </>
  );
}
