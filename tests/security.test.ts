import { describe, expect, it, vi } from 'vitest';

import { blockDuration, createLockStore, GRACE_MS } from '@/security/create-lock-store';
import { normalizeEmail, normalizePhone } from '@/auth/contact';
import { createHttpAuthService } from '@/auth/http-auth-service';
import { isStrongPassword } from '@/auth/password';

import { memoryStore } from './helpers';

function setup() {
  const secrets = memoryStore();
  const storage = memoryStore();
  const clock = { now: 1_000_000 };
  let salts = 0;
  const open = async () => {
    const store = createLockStore({
      secrets: secrets.store,
      storage: storage.store,
      digest: async (text) => `hash(${text})`,
      createSalt: () => `salt${++salts}`,
      now: () => clock.now,
    });
    await store.getState().init();
    return store;
  };
  return { secrets, storage, clock, open };
}

describe('код для входа', () => {
  it('по умолчанию выключен, после установки закрывает при запуске', async () => {
    const { open } = setup();
    const store = await open();
    expect(store.getState().status).toBe('off');
    await store.getState().setPin('1234');
    expect(store.getState().status).toBe('unlocked');

    const next = await open();
    expect(next.getState().status).toBe('locked');
    expect((await next.getState().verify('0000')).ok).toBe(false);
    expect((await next.getState().verify('1234')).ok).toBe(true);
  });

  it('пауза после пяти ошибок переживает перезапуск и не пускает даже верный код', async () => {
    const { open, clock } = setup();
    const store = await open();
    await store.getState().setPin('1234');
    for (let i = 0; i < 4; i++) expect(await store.getState().verify('0000')).toEqual({ ok: false, blockedUntil: 0 });
    expect(await store.getState().verify('0000')).toEqual({ ok: false, blockedUntil: clock.now + 30_000 });

    const next = await open();
    expect((await next.getState().verify('1234')).ok).toBe(false);
    clock.now += 30_000;
    expect((await next.getState().verify('0000')).ok).toBe(false);
    clock.now += 60_000;
    expect((await next.getState().verify('1234')).ok).toBe(true);
    expect([4, 5, 6, 7, 30].map(blockDuration)).toEqual([0, 30_000, 60_000, 120_000, 3_600_000]);
  });

  it('закрывается после минуты вне приложения, но не раньше', async () => {
    const { open, clock } = setup();
    const store = await open();
    await store.getState().setPin('1234');
    store.getState().wentToBackground();
    clock.now += GRACE_MS - 1;
    store.getState().cameToForeground();
    expect(store.getState().status).toBe('unlocked');
    store.getState().wentToBackground();
    clock.now += GRACE_MS;
    store.getState().cameToForeground();
    expect(store.getState().status).toBe('locked');
  });

  it('код от удалённой установки не закрывает новую, сбой чтения не открывает данные', async () => {
    const { open, storage, secrets } = setup();
    await (await open()).getState().setPin('1234');
    storage.data.clear();
    expect((await open()).getState().status).toBe('off');
    expect(secrets.data.size).toBe(0);

    await (await open()).getState().setPin('1234');
    secrets.store.getItem = async () => { throw new Error('недоступно'); };
    const log = vi.spyOn(console, 'error').mockImplementation(() => {});
    expect((await open()).getState().status).toBe('locked');
    log.mockRestore();
  });

  it('отключение стирает код', async () => {
    const { open, secrets } = setup();
    const store = await open();
    await store.getState().setPin('1234');
    await store.getState().setBiometrics(true);
    expect((await open()).getState().biometrics).toBe(true);
    await store.getState().disable();
    expect(secrets.data.size).toBe(0);
    expect((await open()).getState().status).toBe('off');
  });
});

describe('телефон и почта', () => {
  it('номера', () => {
    for (const ok of ['+7 701 123 45 67', '8 (701) 123-45-67', '7011234567', '77011234567']) expect(normalizePhone(ok)).toBe('+77011234567');
    expect(normalizePhone('+380 50 123 45 67')).toBe('+380501234567');
    for (const bad of ['', '+7 701', '123', '+7701123456789', 'abc7011234567']) expect(normalizePhone(bad)).toBeNull();
  });
  it('почта', () => {
    expect(normalizeEmail(' Name@Example.com ')).toBe('name@example.com');
    for (const bad of ['', 'a@b', 'a b@c.kz', '@c.kz', 'a@c..kz']) expect(normalizeEmail(bad)).toBeNull();
  });
});

describe('надёжность пароля', () => {
  it('отклоняет простые, принимает остальные', () => {
    for (const bad of ['короткий1', '1234567890123', 'qwerty123456', 'Password123', 'aaaaaaaaaaaa', 'asel-2027-ok', 'x'.repeat(129)]) {
      expect(isStrongPassword(bad, 'asel@example.com')).toBe(false);
    }
    for (const good of ['синий-Кит-42', 'correct horse battery', 'Zk8#mPq2!vL']) expect(isStrongPassword(good, 'asel@example.com')).toBe(true);
  });
});

describe('клиент сервера', () => {
  const json = (status: number, body: object = {}) =>
    new Response(status === 204 ? null : JSON.stringify(body), { status });
  function setup(reply: (path: string) => Response, native = true) {
    const calls: { path: string; headers: Headers; credentials?: string }[] = [];
    const secrets = memoryStore();
    const send: typeof fetch = async (input, init) => {
      const path = String(input).replace('https://x.test', '');
      calls.push({ path, headers: new Headers(init?.headers), credentials: init?.credentials });
      return reply(path);
    };
    return { calls, secrets, auth: createHttpAuthService({ baseUrl: 'https://x.test', tokens: native ? secrets.store : null, fetch: send }) };
  }
  const contact = { kind: 'email', value: 'a@b.kz' } as const;
  const user = { kind: 'email', contact: 'a@b.kz' };

  it('на телефоне токен хранится в защищённом хранилище и стирается при выходе', async () => {
    const { auth, calls, secrets } = setup((path) => (path.endsWith('logout') ? json(204) : json(200, { user, token: 'secret' })));
    expect(await auth.restore()).toBeNull();
    expect(calls).toHaveLength(0);
    expect(await auth.login(contact, 'пароль')).toEqual(contact);
    expect(await auth.restore()).toEqual(contact);
    expect(calls.at(-1)?.headers.get('authorization')).toBe('Bearer secret');
    await auth.signOut();
    expect(secrets.data.size).toBe(0);
  });

  it('в браузере токен не сохраняется и не передаётся скриптом', async () => {
    const { auth, calls, secrets } = setup(() => json(200, { user }), false);
    await auth.login(contact, 'пароль');
    await auth.restore();
    expect(secrets.data.size).toBe(0);
    expect(calls.every((c) => !c.headers.has('authorization') && !c.headers.has('x-esep-client') && c.credentials === 'same-origin')).toBe(true);
  });

  it('понятные ошибки; неудачное удаление не выдаётся за успех', async () => {
    const code = (status: number, error?: string) => setup(() => json(status, error ? { error } : {})).auth;
    await expect(code(401, 'credentials').login(contact, 'x')).rejects.toMatchObject({ code: 'credentials' });
    await expect(code(429, 'rate').login(contact, 'x')).rejects.toMatchObject({ code: 'rate' });
    await expect(code(400, 'link').reset('t', 'x')).rejects.toMatchObject({ code: 'link' });
    await expect(code(502).forgot(contact)).rejects.toMatchObject({ code: 'unknown' });
    await expect(code(401, 'unauthorized').deleteAccount()).rejects.toMatchObject({ code: 'unknown' });
    const offline = createHttpAuthService({ baseUrl: '', tokens: null, fetch: async () => { throw new TypeError('offline'); } });
    await expect(offline.login(contact, 'x')).rejects.toMatchObject({ code: 'network' });
  });
});
