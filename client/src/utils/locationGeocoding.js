export const mapboxToken = import.meta.env.VITE_MAPBOX_ACCESS_TOKEN?.trim() ?? '';

export function validCoordinates(value) {
  return Array.isArray(value) && value.length === 2 &&
    value.every(Number.isFinite) && Math.abs(value[0]) <= 180 && Math.abs(value[1]) <= 85.051129;
}

export async function geocodeLocation(query, signal, reverse = false, proximity = null) {
  if (!mapboxToken.startsWith('pk.')) throw new Error('Mapbox access is not configured.');
  const params = new URLSearchParams({ access_token: mapboxToken, limit: reverse ? '1' : '5' });
  if (!reverse && validCoordinates(proximity)) params.set('proximity', proximity.join(','));
  const response = await fetch(
    `https://api.mapbox.com/geocoding/v5/mapbox.places/${encodeURIComponent(query)}.json?${params}`,
    { signal },
  );
  if (!response.ok) throw new Error('Address lookup failed.');
  const data = await response.json();
  return (data.features ?? []).filter((f) => validCoordinates(f.center) && typeof f.place_name === 'string')
    .map((f) => ({ coordinates: f.center, address: f.place_name }));
}
