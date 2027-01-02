import { createHash, randomBytes, scrypt, timingSafeEqual, type ScryptOptions } from 'node:crypto';

/** Токены случайны и длинны, поэтому для них достаточно быстрого хеша. Для паролей — только scrypt. */
export const sha256 = (text: string) => createHash('sha256').update(text).digest('hex');

export const randomToken = () => randomBytes(32).toString('base64url');

const SCRYPT = { N: 2 ** 15, r: 8, p: 3 };
const KEY_LENGTH = 32;

/** Один расчёт занимает 32 МБ. Без очереди поток входов исчерпал бы память сервера. */
const MAX_PARALLEL = 3;
const MAX_WAITING = 50;
let running = 0;
const waiting: (() => void)[] = [];

export class OverloadedError extends Error {}

async function derive(password: string, salt: Buffer, options: ScryptOptions): Promise<Buffer> {
  if (running >= MAX_PARALLEL) {
    if (waiting.length >= MAX_WAITING) throw new OverloadedError('Слишком много проверок пароля');
    await new Promise<void>((resolve) => waiting.push(resolve));
  } else {
    running++;
  }
  try {
    return await new Promise<Buffer>((resolve, reject) =>
      scrypt(password.normalize('NFKC'), salt, KEY_LENGTH, { ...options, maxmem: 64 * 1024 * 1024 }, (error, key) =>
        error ? reject(error) : resolve(key),
      ),
    );
  } finally {
    // Место передаётся следующему в очереди, поэтому счётчик уменьшаем, только если ждать некому.
    const next = waiting.shift();
    if (next) next();
    else running--;
  }
}

/** Параметры хранятся рядом с хешем, чтобы позже их можно было усилить. */
export async function hashPassword(password: string): Promise<string> {
  const salt = randomBytes(16);
  const key = await derive(password, salt, SCRYPT);
  return ['scrypt', SCRYPT.N, SCRYPT.r, SCRYPT.p, salt.toString('base64'), key.toString('base64')].join('$');
}

// Проверяется вместо хеша несуществующего пользователя: ответ занимает столько же времени.
const decoy = hashPassword(randomToken());

export async function verifyPassword(password: string, stored: string | undefined): Promise<boolean> {
  const [, N, r, p, salt = '', key = ''] = (stored ?? (await decoy)).split('$');
  const actual = await derive(password, Buffer.from(salt, 'base64'), { N: Number(N), r: Number(r), p: Number(p) });
  return timingSafeEqual(actual, Buffer.from(key, 'base64')) && stored !== undefined;
}
