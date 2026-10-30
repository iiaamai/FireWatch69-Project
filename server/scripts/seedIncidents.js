import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { Incident } from '../src/models/Incident.js';
import { incidentsSeedDataAll } from './incidentsSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

export async function runSeedIncidents({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  let upserted = 0;
  for (const row of incidentsSeedDataAll) {
    await Incident.findByIdAndUpdate(
      row._id,
      { $set: row },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    );
    upserted += 1;
  }

  console.log(`Upserted ${upserted} incident(s).`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedIncidents.js');
if (isMain) {
  runSeedIncidents().catch(async (err) => {
    console.error('Incident seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
