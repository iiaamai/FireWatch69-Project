import 'dotenv/config';
import { connectDb, disconnectDb } from '../src/config/db.js';
import { User } from '../src/models/User.js';
import { Notification } from '../src/models/Notification.js';
import { notificationSeedTemplates } from './notificationsSeedData.js';
import { assertSeedAllowed } from './seedGuard.js';

function idForRecipient(recipientKey, index) {
  const prefix = recipientKey === 'admin' ? '671f000711' : '671f000722';
  return `${prefix}${String(index + 1).padStart(14, '0')}`;
}

export async function runSeedNotifications({ disconnect = true } = {}) {
  assertSeedAllowed();
  await connectDb();

  const adminEmail = (process.env.SEED_ADMIN_EMAIL || 'admin@firewatch69.local').toLowerCase();
  const admin = await User.findOne({ email: adminEmail });
  const leonora = await User.findById('671f00010000000000000001');

  const recipientEntries = [
    admin ? { key: 'admin', user: admin } : null,
    leonora ? { key: 'leonora', user: leonora } : null,
  ].filter(Boolean);

  if (!recipientEntries.length) {
    console.warn('No recipients for notifications seed — run seed:users first.');
    if (disconnect) await disconnectDb();
    return 0;
  }

  let upserted = 0;
  for (const { key, user } of recipientEntries) {
    for (let index = 0; index < notificationSeedTemplates.length; index += 1) {
      const template = notificationSeedTemplates[index];
      const _id = idForRecipient(key, index);
      await Notification.findByIdAndUpdate(
        _id,
        {
          $set: {
            recipient: user._id,
            type: template.type,
            title: template.title,
            body: template.body,
            relatedIncident: template.relatedIncident,
            severity: template.severity,
            readAt: template.readAt,
            channels: ['in_app'],
            deliveryStatus: 'sent',
            createdAt: template.createdAt,
            updatedAt: template.createdAt,
          },
        },
        { upsert: true, new: true, setDefaultsOnInsert: true },
      );
      upserted += 1;
    }
  }

  console.log(`Upserted ${upserted} notification(s) for ${recipientEntries.length} recipient(s).`);
  if (disconnect) await disconnectDb();
  return upserted;
}

const isMain = process.argv[1]?.replace(/\\/g, '/').endsWith('scripts/seedNotifications.js');
if (isMain) {
  runSeedNotifications().catch(async (err) => {
    console.error('Notification seed failed:', err.message);
    await disconnectDb().catch(() => {});
    process.exit(1);
  });
}
