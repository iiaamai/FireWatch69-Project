import { useCallback, useEffect, useMemo, useState } from 'react';
import * as authService from '../services/authService.js';
import { getClientEnv } from '../config/env.js';
import { AuthContext } from './authContext.js';
import { toUserFacingMessage } from '../utils/userFacingError.js';
import { emitSessionExpired, onSessionExpired } from '../services/sessionEvents.js';
import { disableWebPush, restoreWebPush } from '../services/webPush.js';

const SESSION_CHECK_TIMEOUT_MS = 12_000;

export function AuthProvider({ children }) {
  const { useMock } = getClientEnv();
  const [user, setUser] = useState(null);
  const [loading, setLoading] = useState(() => !useMock || Boolean(authService.getStoredToken()));
  const [error, setError] = useState(null);

  useEffect(() => {
    return onSessionExpired(() => {
      void disableWebPush().catch(() => {});
      authService.logout();
      setUser(null);
      setError('Your session expired. Sign in again.');
    });
  }, []);

  useEffect(() => {
    if (useMock && !authService.getStoredToken()) {
      setLoading(false);
      return;
    }

    let cancelled = false;
    const timeoutId = window.setTimeout(() => {
      if (cancelled) return;
      authService.logout();
      setUser(null);
      setError('Session check timed out. Please sign in again.');
      setLoading(false);
      emitSessionExpired();
    }, SESSION_CHECK_TIMEOUT_MS);

    authService
      .bootstrapSession()
      .then((me) => {
        if (!cancelled) {
          setError(null);
          setUser(me);
        }
      })
      .catch((err) => {
        if (!cancelled) {
          setUser(null);
          authService.logout();
          setError(toUserFacingMessage(err));
        }
      })
      .finally(() => {
        window.clearTimeout(timeoutId);
        if (!cancelled) {
          setLoading(false);
        }
      });

    return () => {
      cancelled = true;
      window.clearTimeout(timeoutId);
    };
  }, [useMock]);

  useEffect(() => {
    if (!user || useMock) return undefined;
    return authService.scheduleSilentRefresh(() => {
      authService.fetchMe().then(setUser).catch(() => {});
    });
  }, [user, useMock]);

  const userId = user?.id;
  useEffect(() => {
    if (userId && !useMock) void restoreWebPush().catch(() => {});
  }, [userId, useMock]);

  const login = useCallback(async (email, password) => {
    setLoading(true);
    setError(null);
    try {
      const data = await authService.login(email, password);
      setUser(data.user);
      return data;
    } catch (err) {
      const message = toUserFacingMessage(err, { context: 'login' });
      setError(message);
      const next = new Error(message);
      next.status = err.status;
      throw next;
    } finally {
      setLoading(false);
    }
  }, []);

  const logout = useCallback(async () => {
    await disableWebPush().catch(() => {});
    await authService.logout();
    setUser(null);
    setError(null);
  }, []);

  const refreshUser = useCallback(async () => {
    const me = await authService.fetchMe();
    setUser(me);
    return me;
  }, []);

  const value = useMemo(
    () => ({
      user,
      loading,
      error,
      login,
      logout,
      refreshUser,
      isAuthenticated: Boolean(user),
      useMock,
    }),
    [user, loading, error, login, logout, refreshUser, useMock],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}
