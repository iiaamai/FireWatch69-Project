import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { Assignment } from '../src/models/Assignment.js';
import { Incident } from '../src/models/Incident.js';
import {
  assignmentsSeedData,
  incidentAssignmentLinks,
} from './assignmentsSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

export async function runSeedAssignments({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  let upserted = 0;
  for (const row of assignmentsSeedData) {
    const { primaryForIncident: _primary, ...payload } = row;
    await Assignment.findByIdAndUpdate(
      payload._id,
      { $set: payload },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    );
    upserted += 1;
  }

  for (const link of incidentAssignmentLinks) {
    await Incident.findByIdAndUpdate(link.incidentId, {
      $set: {
        currentAssignment: link.currentAssignment,
        dispatchFailed: link.dispatchFailed,
      },
    });
  }

  console.log(`Upserted ${upserted} assignment(s); linked incidents.`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedAssignments.js');
if (isMain) {
  runSeedAssignments().catch(async (err) => {
    console.error('Assignment seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
