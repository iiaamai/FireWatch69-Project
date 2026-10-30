import { getEnv } from '../src/config/env.js';

export function assertSeedAllowed() {
  const { isProd } = getEnv();
  if (isProd && process.env.ALLOW_PROD_SEED !== 'true') {
    throw new Error('Refusing to seed in production without ALLOW_PROD_SEED=true');
  }
}
