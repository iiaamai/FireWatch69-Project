import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { getEnv } from '../src/config/env.js';
import { User } from '../src/models/User.js';
import { hashPassword } from '../src/utils/password.js';
import { ROLES, ACCOUNT_STATUS } from '../src/constants/roles.js';
import { assertSeedAllowed } from './seedGuard.js';
import { runSeedUsers } from './seedUsers.js';
import { runSeedTeams } from './seedTeams.js';
import { runSeedIncidents } from './seedIncidents.js';
import { runSeedAssignments } from './seedAssignments.js';
import { runSeedIncidentEvents } from './seedIncidentEvents.js';
import { runSeedEvacuationCenters } from './seedEvacuationCenters.js';
import { runSeedActivityLogs } from './seedActivityLogs.js';
import { runSeedNotifications } from './seedNotifications.js';

async function runSeedAdmin() {
  const email = (process.env.SEED_ADMIN_EMAIL || 'admin@firewatch69.local').toLowerCase();
  const password = process.env.SEED_ADMIN_PASSWORD || 'ChangeMe123!';
  const fullName = process.env.SEED_ADMIN_NAME || 'System Admin';

  const existing = await User.findOne({ email });
  if (existing) {
    console.log(`Admin already exists: ${email}`);
    return;
  }

  const passwordHash = await hashPassword(password);
  await User.create({
    fullName,
    email,
    passwordHash,
    role: ROLES.SYSTEM_ADMIN,
    accountStatus: ACCOUNT_STATUS.ACTIVE,
  });

  console.log(`Seeded system_admin: ${email}`);
}

export async function runSeedDemo() {
  assertSeedAllowed();
  const { mongoUri } = getEnv();
  const dbName = mongoUri.split('/').pop()?.split('?')[0] ?? 'unknown';
  console.log(`Seeding demo data (database: ${dbName})…`);

  await connectDb();
  try {
    await runSeedAdmin();
    await runSeedUsers({ disconnect: false });
    await runSeedTeams({ disconnect: false });
    await runSeedIncidents({ disconnect: false });
    await runSeedAssignments({ disconnect: false });
    await runSeedIncidentEvents({ disconnect: false });
    await runSeedEvacuationCenters({ disconnect: false });
    await runSeedActivityLogs({ disconnect: false });
    await runSeedNotifications({ disconnect: false });
    console.log('Demo seed complete.');
  } finally {
    await disconnectDb();
  }
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedDemo.js');
if (isMain) {
  runSeedDemo().catch(async (err) => {
    console.error('Demo seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
