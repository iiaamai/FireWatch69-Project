import { Navigate, useLocation } from 'react-router-dom';
import { useAuth } from '../contexts/AuthContext.jsx';
import { canAccessPath } from '../utils/rbac.js';

export function RequireSystemAdmin({ children }) {
  const { user } = useAuth();
  const { pathname } = useLocation();
  if (!user || !canAccessPath(user.role, pathname)) {
    return <Navigate to="/" replace />;
  }
  return children;
}
