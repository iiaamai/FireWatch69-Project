import { apiFetch } from './httpClient.js';

export async function bulkRecordsApi(entity, action, ids) {
  const body = await apiFetch('/bulk-records', {
    method: 'POST',
    body: JSON.stringify({ entity, action, ids }),
  });
  return body.data;
}
