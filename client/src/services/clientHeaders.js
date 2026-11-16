export const CLIENT_HEADER = 'X-Fw69-Client';
export const CLIENT_WEB = 'web';

export function webClientHeaders(extra = {}) {
  return {
    [CLIENT_HEADER]: CLIENT_WEB,
    ...extra,
  };
}