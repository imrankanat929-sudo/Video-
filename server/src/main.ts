import { createApp } from './app.ts';
import { readConfig } from './config.ts';
import { openDatabase } from './database.ts';
import { createMessenger } from './messages.ts';

const config = readConfig(process.env);
const db = openDatabase(config.databasePath);
const { app, accounts } = await createApp({
  db,
  appUrl: config.appUrl,
  messenger: createMessenger(config),
  smsPerDay: config.smsPerDay,
  logger: true,
});

accounts.cleanUp();
const timer = setInterval(() => accounts.cleanUp(), 60 * 60_000);

for (const signal of ['SIGINT', 'SIGTERM'] as const) {
  process.once(signal, () => {
    clearInterval(timer);
    void app.close().then(() => db.close());
  });
}

await app.listen({ port: config.port, host: config.host });
