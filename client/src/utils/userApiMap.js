import { ROLE_LABELS } from '../data/buildMockStore.js';

const UI_ROLE_TO_API = {
  'System admin': 'system_admin',
  'Barangay official': 'barangay_official',
  Responder: 'responder',
  'Registered resident': 'registered_resident',
};

export function mapApiUserToUi(apiUser) {
  return {
    id: apiUser.id,
    name: apiUser.fullName,
    email: apiUser.email,
    phone: apiUser.phoneNumber ?? '',
    homeAddress: apiUser.homeAddress ?? '',
    role: ROLE_LABELS[apiUser.role] ?? apiUser.role,
    roleKey: apiUser.role,
    department: apiUser.departmentOrTeam ?? '',
    status: apiUser.accountStatus,
    avatar: apiUser.profilePhotoUrl ?? undefined,
    lastActivity: apiUser.updatedAt,
  };
}

export function uiDisplayRoleToApi(displayRole) {
  return UI_ROLE_TO_API[displayRole] ?? undefined;
}

function uiRoleToApi(displayRole, roleKey) {
  return UI_ROLE_TO_API[displayRole] ?? roleKey ?? 'barangay_official';
}

export function mapUiUserToCreatePayload(uiUser, password) {
  return {
    fullName: uiUser.name,
    email: uiUser.email,
    password,
    role: uiRoleToApi(uiUser.role, uiUser.roleKey),
    phoneNumber: uiUser.phone?.trim() || undefined,
    homeAddress: uiUser.homeAddress?.trim() || undefined,
    accountStatus: uiUser.status,
    departmentOrTeam: uiUser.department?.trim() || undefined,
  };
}

export function mapUiUserToUpdatePayload(uiUser, password) {
  const payload = {
    fullName: uiUser.name,
    email: uiUser.email,
    role: uiRoleToApi(uiUser.role, uiUser.roleKey),
    phoneNumber: uiUser.phone?.trim() || undefined,
    homeAddress: uiUser.homeAddress?.trim(),
    accountStatus: uiUser.status,
    departmentOrTeam: uiUser.department?.trim() || undefined,
  };
  if (password?.trim()) {
    payload.password = password.trim();
  }
  return payload;
}

export function mapUiStatusToApi(status) {
  return status;
}
