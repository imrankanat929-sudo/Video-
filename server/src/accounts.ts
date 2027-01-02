import { randomInt, randomUUID } from 'node:crypto';
import type { DatabaseSync } from 'node:sqlite';

import type { Contact, ContactKind } from '../../src/auth/contact.ts';
import { hashPassword, randomToken, sha256, verifyPassword } from './crypto.ts';
import { transaction } from './database.ts';
import { messages, type Message } from './messages.ts';

const MINUTE = 60_000;
const DAY = 24 * 60 * MINUTE;
const CODE_TTL = 15 * MINUTE;
const CODE_ATTEMPTS = 5;
const RESET_TTL = 30 * MINUTE;
const SESSION_TTL = { user: 30 * DAY, admin: 12 * 60 * MINUTE };
const EVENTS_TTL = 90 * DAY;

export interface User {
  id: string;
  kind: ContactKind;
  contact: string;
  role: 'user' | 'admin';
  blocked: number;
}

interface UserRow extends User {
  password_hash: string;
}

export interface Session {
  token: string;
  expiresAt: number;
  user: User;
}

interface Dependencies {
  db: DatabaseSync;
  appUrl: string;
  /** Отправляет сообщение, не задерживая ответ: по времени ответа нельзя понять, есть ли аккаунт. */
  send(to: Contact, message: Message): void;
  now(): number;
}

export function createAccounts({ db, appUrl, send, now }: Dependencies) {
  const findByContact = (contact: string) =>
    db.prepare('SELECT * FROM users WHERE contact = ?').get(contact) as unknown as UserRow | undefined;

  const openSession = (user: User): Session => {
    const token = randomToken();
    const expiresAt = now() + SESSION_TTL[user.role];
    db.prepare('INSERT INTO sessions VALUES (?, ?, ?, ?)').run(sha256(token), user.id, now(), expiresAt);
    db.prepare('UPDATE users SET last_login_at = ? WHERE id = ?').run(now(), user.id);
    return { token, expiresAt, user };
  };

  return {
    /** Ответ одинаков для нового и занятого контакта: иначе так можно узнать, кто у нас зарегистрирован. */
    async register(contact: Contact, password: string): Promise<string> {
      const passwordHash = await hashPassword(password);
      const id = randomToken();
      if (findByContact(contact.value)) {
        send(contact, messages.alreadyRegistered(appUrl));
        return id;
      }
      const code = String(randomInt(1_000_000)).padStart(6, '0');
      // Код привязан к конкретной заявке. Чужая заявка на ту же почту не подставит свой пароль.
      db.prepare(
        'INSERT INTO registrations (id_hash, kind, contact, password_hash, code_hash, expires_at) VALUES (?, ?, ?, ?, ?, ?)',
      ).run(sha256(id), contact.kind, contact.value, passwordHash, sha256(`${id}:${code}`), now() + CODE_TTL);
      send(contact, messages.code(code));
      return id;
    },

    confirm(id: string, code: string): Session | null {
      return transaction(db, () => {
        const row = db
          .prepare(
            `UPDATE registrations SET attempts = attempts + 1
             WHERE id_hash = ? AND expires_at > ? AND attempts < ? RETURNING *`,
          )
          .get(sha256(id), now(), CODE_ATTEMPTS) as
          | { kind: ContactKind; contact: string; password_hash: string; code_hash: string }
          | undefined;
        if (!row || row.code_hash !== sha256(`${id}:${code}`)) return null;
        db.prepare('DELETE FROM registrations WHERE contact = ?').run(row.contact);
        if (findByContact(row.contact)) return null;
        const user: User = { id: randomUUID(), kind: row.kind, contact: row.contact, role: 'user', blocked: 0 };
        db.prepare(
          'INSERT INTO users (id, kind, contact, password_hash, consent_at, created_at) VALUES (?, ?, ?, ?, ?, ?)',
        ).run(user.id, user.kind, user.contact, row.password_hash, now(), now());
        return openSession(user);
      });
    },

    async login(contact: string, password: string): Promise<Session | 'wrong' | 'blocked'> {
      const before = findByContact(contact);
      if (!(await verifyPassword(password, before?.password_hash))) return 'wrong';
      // Пока считался хеш, пароль могли сменить, а аккаунт — заблокировать или удалить.
      const user = findByContact(contact);
      if (!user || user.password_hash !== before?.password_hash) return 'wrong';
      return user.blocked ? 'blocked' : openSession(user);
    },

    requestReset(contact: Contact) {
      const user = findByContact(contact.value);
      if (!user || user.blocked) return;
      const token = randomToken();
      // Новая ссылка отменяет прежнюю.
      db.prepare(
        `INSERT INTO resets VALUES (?, ?, ?)
         ON CONFLICT (user_id) DO UPDATE SET token_hash = excluded.token_hash, expires_at = excluded.expires_at`,
      ).run(sha256(token), user.id, now() + RESET_TTL);
      // Часть после # браузер на сервер не отправляет, поэтому токен не попадёт в журналы.
      send(contact, messages.reset(`${appUrl}/reset#${token}`));
    },

    async reset(token: string, password: string): Promise<User | null> {
      const tokenHash = sha256(token);
      const valid = db.prepare('SELECT 1 FROM resets WHERE token_hash = ? AND expires_at > ?').get(tokenHash, now());
      if (!valid) return null;
      const passwordHash = await hashPassword(password);
      return transaction(db, () => {
        // Удаление и есть проверка одноразовости: из двух одновременных запросов сработает один.
        const used = db
          .prepare('DELETE FROM resets WHERE token_hash = ? AND expires_at > ? RETURNING user_id')
          .get(tokenHash, now()) as { user_id: string } | undefined;
        if (!used) return null;
        const user = db
          .prepare('UPDATE users SET password_hash = ? WHERE id = ? RETURNING *')
          .get(passwordHash, used.user_id) as unknown as UserRow;
        db.prepare('DELETE FROM sessions WHERE user_id = ?').run(user.id);
        send({ kind: user.kind, value: user.contact }, messages.passwordChanged());
        return user;
      });
    },

    /** Роль и блокировка читаются из базы при каждом запросе, а не берутся из сессии. */
    authenticate(token: string): User | null {
      const row = db
        .prepare(
          `SELECT u.id, u.kind, u.contact, u.role, u.blocked FROM sessions s JOIN users u ON u.id = s.user_id
           WHERE s.token_hash = ? AND s.expires_at > ? AND u.blocked = 0`,
        )
        .get(sha256(token), now());
      return (row as unknown as User | undefined) ?? null;
    },

    logout(token: string) {
      db.prepare('DELETE FROM sessions WHERE token_hash = ?').run(sha256(token));
    },

    remove(user: User) {
      transaction(db, () => {
        db.prepare('DELETE FROM users WHERE id = ?').run(user.id);
        db.prepare('DELETE FROM registrations WHERE contact = ?').run(user.contact);
      });
    },

    list(search: string, offset: number) {
      const pattern = `%${search.replace(/[\\%_]/g, '\\$&')}%`;
      return db
        .prepare(
          `SELECT id, contact, role, blocked, created_at AS createdAt, last_login_at AS lastLoginAt
           FROM users WHERE contact LIKE ? ESCAPE '\\' ORDER BY created_at DESC LIMIT 50 OFFSET ?`,
        )
        .all(pattern, offset);
    },

    setBlocked(id: string, blocked: boolean): User | null {
      return transaction(db, () => {
        // Администратора из панели заблокировать нельзя: роль снимают командой на сервере.
        const user = db
          .prepare(`UPDATE users SET blocked = ? WHERE id = ? AND role = 'user' RETURNING *`)
          .get(blocked ? 1 : 0, id) as unknown as User | undefined;
        if (!user) return null;
        if (blocked) {
          db.prepare('DELETE FROM sessions WHERE user_id = ?').run(id);
          db.prepare('DELETE FROM resets WHERE user_id = ?').run(id);
        }
        return user;
      });
    },

    /** Вызывается только из командной строки на сервере. */
    setRole(contact: string, role: User['role']): boolean {
      return transaction(db, () => {
        const user = findByContact(contact);
        if (!user) return false;
        db.prepare('UPDATE users SET role = ? WHERE id = ?').run(role, user.id);
        db.prepare('DELETE FROM sessions WHERE user_id = ?').run(user.id);
        return true;
      });
    },

    cleanUp() {
      for (const table of ['registrations', 'resets', 'sessions']) {
        db.prepare(`DELETE FROM ${table} WHERE expires_at <= ?`).run(now());
      }
      db.prepare('DELETE FROM limits WHERE reset_at <= ?').run(now());
      db.prepare('DELETE FROM events WHERE at <= ?').run(now() - EVENTS_TTL);
    },
  };
}

export type Accounts = ReturnType<typeof createAccounts>;
