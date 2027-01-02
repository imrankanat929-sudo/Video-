import { chownSync, existsSync, mkdirSync } from 'node:fs';
import { dirname } from 'node:path';

/** Пользователь node в официальном образе Node.js. */
const NODE_ID = 1000;

/** В контейнере процесс стартует от root: готовим папку базы и навсегда отказываемся от лишних прав. */
export function dropPrivileges(databasePath: string) {
  if (process.getuid?.() !== 0) return;
  const folder = dirname(databasePath);
  mkdirSync(folder, { recursive: true });
  for (const path of [folder, databasePath, `${databasePath}-wal`, `${databasePath}-shm`]) {
    if (existsSync(path)) chownSync(path, NODE_ID, NODE_ID);
  }
  process.setgroups?.([]);
  process.setgid?.(NODE_ID);
  process.setuid?.(NODE_ID);
}
