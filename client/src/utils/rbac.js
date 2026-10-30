export const API_ROLES = {
  SYSTEM_ADMIN: 'system_admin',
  BARANGAY_OFFICIAL: 'barangay_official',
};

const ADMIN_ONLY_PATHS = ['/users', '/logs'];

export function isSystemAdmin(role) {
  return role === API_ROLES.SYSTEM_ADMIN;
}

export function isOfficialsWebRole(role) {
  return role === API_ROLES.SYSTEM_ADMIN || role === API_ROLES.BARANGAY_OFFICIAL;
}

export function canAccessPath(role, path) {
  if (!isOfficialsWebRole(role)) return false;
  const normalized = path.split('?')[0];
  if (ADMIN_ONLY_PATHS.some((p) => normalized === p || normalized.startsWith(`${p}/`))) {
    return isSystemAdmin(role);
  }
  return true;
}

export function navItemVisible(role, item) {
  if (item.adminOnly && !isSystemAdmin(role)) return false;
  return isOfficialsWebRole(role);
}
