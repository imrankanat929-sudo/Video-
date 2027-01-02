import { createStore } from 'zustand/vanilla';

import type { KeyValueStore } from '@/data/key-value-store';

import type { SecretStore } from './secret-store';

export const PIN_LENGTH = 4;
/** Столько можно провести вне приложения, не вводя код снова: хватает, чтобы заглянуть в чек или калькулятор. */
export const GRACE_MS = 60_000;
const FREE_ATTEMPTS = 5;
const FIRST_BLOCK_MS = 30_000;
const MAX_BLOCK_MS = 3_600_000;

const SECRET_KEY = 'esep.lock';
const MARKER_KEY = 'esap/v1/lock';

interface LockRecord {
  salt: string;
  hash: string;
  biometrics: boolean;
  failures: number;
  blockedUntil: number;
}

export type VerifyResult = { ok: true } | { ok: false; blockedUntil: number };

export interface LockState {
  status: 'loading' | 'off' | 'locked' | 'unlocked';
  biometrics: boolean;
  blockedUntil: number;

  init(): Promise<void>;
  setPin(pin: string): Promise<void>;
  /** Проверяет код и учитывает неудачные попытки; сам по себе ничего не открывает. */
  verify(pin: string): Promise<VerifyResult>;
  unlock(): void;
  setBiometrics(enabled: boolean): Promise<void>;
  disable(): Promise<void>;
  wentToBackground(): void;
  cameToForeground(): void;
}

interface Dependencies {
  secrets: SecretStore;
  storage: Pick<KeyValueStore, 'getItem' | 'setItem' | 'removeItem'>;
  digest(text: string): Promise<string>;
  createSalt(): string;
  now(): number;
}

/** После пяти ошибок пауза: 30 секунд, затем вдвое дольше за каждую следующую, но не больше часа. */
export function blockDuration(failures: number): number {
  if (failures < FREE_ATTEMPTS) return 0;
  return Math.min(MAX_BLOCK_MS, FIRST_BLOCK_MS * 2 ** (failures - FREE_ATTEMPTS));
}

/**
 * Код из четырёх цифр легко перебрать, если прочитать хеш. Поэтому защита держится на двух вещах:
 * хеш лежит в защищённом хранилище системы, а число попыток ограничено и переживает перезапуск.
 */
export function createLockStore({ secrets, storage, digest, createSalt, now }: Dependencies) {
  const read = async (): Promise<LockRecord | null> => {
    const json = await secrets.getItem(SECRET_KEY);
    return json ? (JSON.parse(json) as LockRecord) : null;
  };
  const write = (record: LockRecord) => secrets.setItem(SECRET_KEY, JSON.stringify(record));
  const hashOf = (pin: string, salt: string) => digest(`${salt}:${pin}`);
  let leftAt: number | null = null;

  return createStore<LockState>()((set, get) => ({
    status: 'loading',
    biometrics: false,
    blockedUntil: 0,

    async init() {
      try {
        // Keychain переживает удаление приложения. Без метки рядом с данными код остался от прошлой установки.
        if ((await storage.getItem(MARKER_KEY)) === null) {
          await secrets.removeItem(SECRET_KEY);
          set({ status: 'off' });
          return;
        }
        const record = await read();
        set(
          record
            ? { status: 'locked', biometrics: record.biometrics, blockedUntil: record.blockedUntil }
            : { status: 'off' },
        );
      } catch (error) {
        // Сбой чтения не должен открывать данные.
        console.error('Не удалось прочитать код', error);
        set({ status: 'locked' });
      }
    },

    async setPin(pin) {
      const salt = createSalt();
      const biometrics = get().biometrics;
      await write({ salt, hash: await hashOf(pin, salt), biometrics, failures: 0, blockedUntil: 0 });
      await storage.setItem(MARKER_KEY, '1');
      set({ status: 'unlocked', blockedUntil: 0 });
    },

    async verify(pin) {
      const record = await read();
      if (!record) throw new Error('Код не найден');
      if (record.blockedUntil > now()) return { ok: false, blockedUntil: record.blockedUntil };

      if ((await hashOf(pin, record.salt)) === record.hash) {
        if (record.failures > 0) await write({ ...record, failures: 0, blockedUntil: 0 });
        set({ blockedUntil: 0 });
        return { ok: true };
      }
      const failures = record.failures + 1;
      const pause = blockDuration(failures);
      const blockedUntil = pause > 0 ? now() + pause : 0;
      await write({ ...record, failures, blockedUntil });
      set({ blockedUntil });
      return { ok: false, blockedUntil };
    },

    unlock() {
      leftAt = null;
      set({ status: 'unlocked' });
    },

    async setBiometrics(enabled) {
      const record = await read();
      if (!record) throw new Error('Код не найден');
      await write({ ...record, biometrics: enabled });
      set({ biometrics: enabled });
    },

    async disable() {
      await secrets.removeItem(SECRET_KEY);
      await storage.removeItem(MARKER_KEY);
      set({ status: 'off', biometrics: false, blockedUntil: 0 });
    },

    wentToBackground() {
      leftAt ??= now();
    },

    cameToForeground() {
      // Отрицательная разница значит, что часы перевели назад, — тоже просим код.
      const away = leftAt === null ? 0 : now() - leftAt;
      leftAt = null;
      if (get().status === 'unlocked' && (away >= GRACE_MS || away < 0)) set({ status: 'locked' });
    },
  }));
}
