import { apiFetch, buildQuery } from './httpClient.js';
import { mapApiCenterToUi, mapUiCenterToApiPayload } from '../utils/evacuationApiMap.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';

export async function fetchEvacuationCentersPage(params = {}) {
  const body = await apiFetch(`/evacuation-centers${buildQuery({ limit: TABLE_PAGE_SIZE, ...params })}`);
  return {
    centers: body.data.centers.map((row) => mapApiCenterToUi(row)),
    meta: body.meta,
  };
}

export async function patchEvacuationCenterApi(id, payload) {
  const body = await apiFetch(`/evacuation-centers/${id}`, {
    method: 'PATCH',
    body: JSON.stringify(payload),
  });
  return mapApiCenterToUi(body.data.center);
}

export async function createEvacuationCenterApi(center) {
  const body = await apiFetch('/evacuation-centers', {
    method: 'POST',
    body: JSON.stringify(mapUiCenterToApiPayload(center, { isCreate: true })),
  });
  return mapApiCenterToUi(body.data.center);
}

export async function updateEvacuationCenterApi(id, center) {
  return patchEvacuationCenterApi(id, mapUiCenterToApiPayload(center));
}

export async function deleteEvacuationCenterApi(id) {
  await apiFetch(`/evacuation-centers/${id}`, { method: 'DELETE' });
}

export async function restoreEvacuationCenterApi(id) {
  const body = await apiFetch(`/evacuation-centers/${id}/restore`, { method: 'POST' });
  return mapApiCenterToUi(body.data.center);
}
