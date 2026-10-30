import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { User } from '../src/models/User.js';
import { hashPassword } from '../src/utils/password.js';
import { usersSeedData } from './usersSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

export async function runSeedUsers({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  const password = process.env.SEED_DEMO_PASSWORD || 'Responder123!';
  const passwordHash = await hashPassword(password);
  let upserted = 0;

  for (const row of usersSeedData) {
    await User.findByIdAndUpdate(
      row._id,
      { $set: { ...row, passwordHash } },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    );
    upserted += 1;
  }

  console.log(`Upserted ${upserted} demo user(s). Dev password: ${password} (SEED_DEMO_PASSWORD).`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedUsers.js');
if (isMain) {
  runSeedUsers().catch(async (err) => {
    console.error('User seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
