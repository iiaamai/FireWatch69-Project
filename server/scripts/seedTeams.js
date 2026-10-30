import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { Team } from '../src/models/Team.js';
import { teamsSeedData } from './teamsSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

export async function runSeedTeams({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  let upserted = 0;
  for (const row of teamsSeedData) {
    await Team.findByIdAndUpdate(row._id, { $set: row }, { upsert: true, new: true, setDefaultsOnInsert: true });
    upserted += 1;
  }

  console.log(`Upserted ${upserted} team(s).`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedTeams.js');
if (isMain) {
  runSeedTeams().catch(async (err) => {
    console.error('Team seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
