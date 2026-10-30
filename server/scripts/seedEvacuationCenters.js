import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { EvacuationCenter } from '../src/models/EvacuationCenter.js';
import { evacuationCentersSeedData } from './evacuationCentersSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

export async function runSeedEvacuationCenters({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  let upserted = 0;
  for (const row of evacuationCentersSeedData) {
    await EvacuationCenter.findByIdAndUpdate(row._id, { $set: row }, { upsert: true, new: true, setDefaultsOnInsert: true });
    upserted += 1;
  }

  console.log(`Upserted ${upserted} evacuation center(s).`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedEvacuationCenters.js');
if (isMain) {
  runSeedEvacuationCenters().catch(async (err) => {
    console.error('Evacuation center seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
