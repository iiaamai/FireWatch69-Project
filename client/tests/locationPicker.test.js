import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { createElement } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import react from '@vitejs/plugin-react';
import { createServer } from 'vite';

let server;
let geocoding;
let CreateIncidentDialog;
let CenterFormDialog;
const previousToken = process.env.VITE_MAPBOX_ACCESS_TOKEN;

before(async () => {
  // Use a fake public token and render the outer dialogs without browser portals.
  process.env.VITE_MAPBOX_ACCESS_TOKEN = 'pk.test';
  server = await createServer({
    configFile: false,
    plugins: [{
      name: 'test-dialog-shell',
      enforce: 'pre',
      load(id) {
        if (!id.replaceAll('\\', '/').endsWith('/src/components/Dialog.jsx')) return null;
        return `export function Dialog({ isOpen, children }) { return isOpen ? children : null; }
          export function DialogHeader({ children }) { return children; }
          export function DialogContent({ children }) { return children; }
          export function DialogFooter({ children }) { return children; }`;
      },
    }, react()],
    server: { middlewareMode: true, hmr: false, watch: null },
    appType: 'custom',
  });
  geocoding = await server.ssrLoadModule('/src/utils/locationGeocoding.js');
  ({ CreateIncidentDialog } = await server.ssrLoadModule('/src/components/history/CreateIncidentDialog.jsx'));
  ({ CenterFormDialog } = await server.ssrLoadModule('/src/components/evacuation/CenterFormDialog.jsx'));
});

after(async () => {
  await server?.close();
  if (previousToken === undefined) delete process.env.VITE_MAPBOX_ACCESS_TOKEN;
  else process.env.VITE_MAPBOX_ACCESS_TOKEN = previousToken;
});

test('coordinates reject invalid values and preserve longitude/latitude order', () => {
  assert.equal(geocoding.validCoordinates([121.03, 14.6]), true);
  for (const value of [null, [14], [NaN, 1], [181, 0], [0, 86], ['121', 14]]) {
    assert.equal(geocoding.validCoordinates(value), false);
  }
});

test('search filters invalid features and passes cancellation signal', async (t) => {
  const controller = new AbortController();
  const fetchMock = t.mock.method(globalThis, 'fetch', async () => ({
    ok: true,
    json: async () => ({ features: [
      { center: [121.03, 14.6], place_name: 'Test address' },
      { center: [200, 14], place_name: 'Invalid' },
      { center: [121, 14] },
    ] }),
  }));
  assert.deepEqual(await geocoding.geocodeLocation('Test address', controller.signal), [
    { coordinates: [121.03, 14.6], address: 'Test address' },
  ]);
  const [url, options] = fetchMock.mock.calls[0].arguments;
  assert.match(url, /Test%20address/);
  assert.equal(new URL(url).searchParams.get('limit'), '5');
  assert.equal(options.signal, controller.signal);
});

test('reverse lookup uses one result and reports failed requests', async (t) => {
  const fetchMock = t.mock.method(globalThis, 'fetch', async () => ({ ok: false }));
  await assert.rejects(geocoding.geocodeLocation('121.03,14.6', undefined, true), /Address lookup failed/);
  assert.equal(new URL(fetchMock.mock.calls[0].arguments[0]).searchParams.get('limit'), '1');
});

test('Create Incident exposes the shared location picker', () => {
  const html = renderToStaticMarkup(createElement(CreateIncidentDialog, {
    isOpen: true, teamNames: ['Test team'], nextNumber: 1,
  }));
  assert.match(html, /Incident location/);
  assert.match(html, /Pick location on map/);
  assert.match(html, /Create record/);
});

test('Evacuation Center exposes the shared picker and retains the saved address', () => {
  const html = renderToStaticMarkup(createElement(CenterFormDialog, {
    isOpen: true,
    center: { id: 'test', name: 'Test center', address: 'Saved address', position: { x: 50, y: 50 }, capacity: 10, occupants: 0, facilities: [] },
  }));
  assert.match(html, /Change map location/);
  assert.match(html, /Saved address/);
  assert.match(html, /Save changes/);
});
