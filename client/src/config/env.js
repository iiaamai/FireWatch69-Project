export function getClientEnv() {
  // Layer C default: live API. Set VITE_USE_MOCK=true for offline Layer B demos.
  const useMock = import.meta.env.VITE_USE_MOCK === 'true';
  const apiUrl = (import.meta.env.VITE_API_URL || 'http://localhost:3000/api').replace(/\/$/, '');
  return { useMock, apiUrl };
}
