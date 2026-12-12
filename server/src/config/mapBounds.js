const MAX_VERTICES = 2000;
const MERCATOR_LIMIT = 85.05112878;

function validCoordinate(value) {
  return Array.isArray(value) && value.length === 2 &&
    Number.isFinite(value[0]) && Math.abs(value[0]) <= 180 &&
    Number.isFinite(value[1]) && Math.abs(value[1]) <= MERCATOR_LIMIT;
}

export function parseMapBounds(enabled, raw) {
  if (enabled?.trim().toLowerCase() !== 'true' || !raw?.trim()) return null;
  let polygon;
  try { polygon = JSON.parse(raw); } catch { return null; }
  // The first release supports a single, closed service-area polygon without holes.
  const ring = polygon?.type === 'Polygon' && polygon.coordinates?.length === 1
    ? polygon.coordinates[0] : null;
  if (!Array.isArray(ring) || ring.length < 4 || ring.length > MAX_VERTICES || !ring.every(validCoordinate)) return null;
  const [firstLng, firstLat] = ring[0];
  if (ring.at(-1)[0] !== firstLng || ring.at(-1)[1] !== firstLat) return null;
  let west = firstLng, east = firstLng, south = firstLat, north = firstLat, area = 0;
  for (let i = 0; i < ring.length - 1; i += 1) {
    const [lng, lat] = ring[i];
    const [nextLng, nextLat] = ring[i + 1];
    west = Math.min(west, lng); east = Math.max(east, lng);
    south = Math.min(south, lat); north = Math.max(north, lat);
    area += (lng - firstLng) * (nextLat - firstLat) - (nextLng - firstLng) * (lat - firstLat);
  }
  if (Math.abs(area) < 1e-12 || east - west >= 180 || north <= south) return null;
  return { ring, cameraBounds: [[west, south], [east, north]] };
}

export function pointWithinMapBounds(point, bounds) {
  if (!bounds) return true;
  if (!validCoordinate(point)) return false;
  const [x, y] = point;
  const { ring, cameraBounds: [[west, south], [east, north]] } = bounds;
  if (x < west || x > east || y < south || y > north) return false;
  let inside = false;
  for (let i = 0; i < ring.length - 1; i += 1) {
    const [ax, ay] = ring[i];
    const [bx, by] = ring[i + 1];
    const cross = (x - ax) * (by - ay) - (y - ay) * (bx - ax);
    if (Math.abs(cross) < 1e-12 && x >= Math.min(ax, bx) && x <= Math.max(ax, bx) &&
        y >= Math.min(ay, by) && y <= Math.max(ay, by)) return true;
    if ((ay > y) !== (by > y) && x < ax + ((y - ay) * (bx - ax)) / (by - ay)) inside = !inside;
  }
  return inside;
}

let warned = false;
export function getServerMapBounds() {
  const enabled = process.env.MAP_BOUNDS_ENABLED;
  const bounds = parseMapBounds(enabled, process.env.MAP_BOUNDS_GEOJSON);
  if (enabled?.trim().toLowerCase() === 'true' && !bounds && !warned) {
    warned = true;
    console.warn('FireWatch map bounds are enabled without a valid polygon; SOS boundary enforcement is off.');
  }
  return bounds;
}
