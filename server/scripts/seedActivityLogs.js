import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { ActivityLog } from '../src/models/ActivityLog.js';
import { activityLogsSeedData } from './activityLogsSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

export async function runSeedActivityLogs({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  let upserted = 0;
  for (const row of activityLogsSeedData) {
    await ActivityLog.findByIdAndUpdate(row._id, { $set: row }, { upsert: true, new: true, setDefaultsOnInsert: true });
    upserted += 1;
  }

  console.log(`Upserted ${upserted} activity log(s).`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedActivityLogs.js');
if (isMain) {
  runSeedActivityLogs().catch(async (err) => {
    console.error('Activity log seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
