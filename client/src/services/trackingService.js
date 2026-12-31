import { apiFetch } from './httpClient.js';

export async function fetchActiveResponderLocations() {
  const body = await apiFetch('/tracking/active/responders', { cache: 'no-store' });
  return body.data.locations ?? [];
}
