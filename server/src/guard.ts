import type { DatabaseSync } from 'node:sqlite';

export type EventType =
  | 'registered'
  | 'login'
  | 'login_wrong'
  | 'login_blocked'
  | 'code_wrong'
  | 'reset_requested'
  | 'reset_done'
  | 'reset_invalid'
  | 'limited'
  | 'foreign_origin'
  | 'admin_denied'
  | 'user_blocked'
  | 'user_unblocked'
  | 'account_deleted';

/** События, на которые администратору стоит обратить внимание. */
export const SUSPICIOUS: readonly EventType[] = [
  'login_wrong',
  'login_blocked',
  'code_wrong',
  'reset_invalid',
  'limited',
  'foreign_origin',
  'admin_denied',
];

/** В журнал попадает только часть адреса: для расследования хватает, а лишние данные не копятся. */
export function maskContact(contact: string): string {
  const [name = '', domain] = contact.split('@');
  return domain ? `${name.slice(0, 2)}***@${domain}` : contact ? `${name.slice(0, 5)}***${name.slice(-2)}` : '';
}

/** Владельцу IPv6 обычно принадлежит вся подсеть /64, поэтому считаем её одним адресом. */
export function addressKey(ip: string): string {
  if (!ip.includes(':') || ip.startsWith('::ffff:')) return ip;
  const [head = '', tail = ''] = ip.split('::');
  const left = head.split(':').filter(Boolean);
  const right = tail.split(':').filter(Boolean);
  const zeros = ip.includes('::') ? Array<string>(Math.max(0, 8 - left.length - right.length)).fill('0') : [];
  return `${[...left, ...zeros, ...right].slice(0, 4).join(':')}::/64`;
}

/** Ограничение попыток и журнал. Счётчики лежат в базе, поэтому перезапуск их не обнуляет. */
export function createGuard(db: DatabaseSync, now: () => number) {
  return {
    /** Засчитывает попытку. Возвращает true, пока лимит не превышен. */
    allow(key: string, limit: number, windowMs: number): boolean {
      const row = db
        .prepare(
          `INSERT INTO limits VALUES (?1, 1, ?2)
           ON CONFLICT (key) DO UPDATE SET
             count = CASE WHEN reset_at <= ?3 THEN 1 ELSE count + 1 END,
             reset_at = CASE WHEN reset_at <= ?3 THEN ?2 ELSE reset_at END
           RETURNING count`,
        )
        .get(key, now() + windowMs, now()) as { count: number };
      return row.count <= limit;
    },

    forgive(key: string) {
      db.prepare('DELETE FROM limits WHERE key = ?').run(key);
    },

    log(type: EventType, contact: string, ip: string, agent: string) {
      db.prepare('INSERT INTO events (at, type, contact, ip, agent) VALUES (?, ?, ?, ?, ?)').run(
        now(),
        type,
        maskContact(contact),
        ip,
        agent.slice(0, 200),
      );
    },

    events(onlySuspicious: boolean, before: number) {
      const types = onlySuspicious ? `AND type IN (${SUSPICIOUS.map((t) => `'${t}'`).join(',')})` : '';
      return db.prepare(`SELECT * FROM events WHERE id < ? ${types} ORDER BY id DESC LIMIT 100`).all(before);
    },
  };
}
