const WEB = 'web';
const RESIDENT = 'resident';
const RESPONDER = 'responder';

export function getClientPlatform(req) {
  const raw = String(req.headers['x-fw69-client'] || '').trim().toLowerCase();
  if (raw === WEB || raw === RESIDENT || raw === RESPONDER) {
    return raw;
  }
  return null;
}

export function isWebClient(req) {
  return getClientPlatform(req) === WEB;
}