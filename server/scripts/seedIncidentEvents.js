import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { IncidentEvent } from '../src/models/IncidentEvent.js';
import { incidentEventsSeedData } from './incidentEventsSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

export async function runSeedIncidentEvents({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  let upserted = 0;
  for (const row of incidentEventsSeedData) {
    await IncidentEvent.findByIdAndUpdate(
      row._id,
      { $set: row },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    );
    upserted += 1;
  }

  console.log(`Upserted ${upserted} incident event(s).`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedIncidentEvents.js');
if (isMain) {
  runSeedIncidentEvents().catch(async (err) => {
    console.error('Incident event seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
