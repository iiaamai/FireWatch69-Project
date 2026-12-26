import { apiFetch } from './httpClient.js';

export async function fetchActiveResponderLocations() {
  const body = await apiFetch('/tracking/active/responders');
  return body.data.locations ?? [];
}
