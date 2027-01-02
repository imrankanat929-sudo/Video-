import { describe, expect, it, vi } from 'vitest';

import { blockDuration, createLockStore, GRACE_MS } from '@/security/create-lock-store';
import { normalizeEmail, normalizePhone } from '@/auth/contact';
import { createSupabaseAuthService } from '@/auth/supabase-auth-service';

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

describe('вход через Supabase', () => {
  const json = (status: number, body: unknown) =>
    new Response(status === 204 ? null : JSON.stringify(body), { status, headers: { 'content-type': 'application/json' } });

  function server(routes: Record<string, () => Response>) {
    const calls: { path: string; body: unknown; auth: string | null }[] = [];
    const send: typeof fetch = async (input, init) => {
      const path = String(input).replace('https://x.test', '').split('?')[0] ?? '';
      calls.push({ path, body: init?.body ? JSON.parse(String(init.body)) : null, auth: new Headers(init?.headers).get('authorization') });
      return (routes[path] ?? (() => json(404, {})))();
    };
    const secrets = memoryStore();
    const create = () => createSupabaseAuthService({ url: 'https://x.test/', publicKey: 'public', storage: secrets.store, fetch: send });
    return { calls, secrets, create };
  }
  const session = { access_token: 'token', refresh_token: 'refresh', token_type: 'bearer', expires_in: 3600, user: { id: 'u1', phone: '77011234567', email: '' } };
  const phone = { kind: 'phone', value: '+77011234567' } as const;

  it('отправка кода, вход, восстановление и удаление аккаунта', async () => {
    const { calls, create, secrets } = server({
      '/auth/v1/otp': () => json(200, {}),
      '/auth/v1/verify': () => json(200, session),
      '/auth/v1/logout': () => json(403, {}),
      '/functions/v1/delete-account': () => json(204, null),
    });
    const auth = create();
    expect(await auth.restore()).toBeNull();
    await auth.sendCode(phone);
    expect(calls[0]).toMatchObject({ path: '/auth/v1/otp', body: { phone: '+77011234567' } });
    expect(await auth.confirmCode(phone, '123456')).toEqual(phone);
    expect(calls[1]?.body).toMatchObject({ phone: '+77011234567', token: '123456', type: 'sms' });
    expect(await create().restore()).toEqual(phone);

    await auth.deleteAccount();
    expect(calls.find((c) => c.path.startsWith('/functions'))?.auth).toBe('Bearer token');
    expect(secrets.data.size).toBe(0);
  });

  it('понятные ошибки', async () => {
    const wrong = server({ '/auth/v1/verify': () => json(403, { error_code: 'otp_expired', msg: 'x' }) }).create();
    await expect(wrong.confirmCode(phone, '000000')).rejects.toMatchObject({ code: 'code' });
    const busy = server({ '/auth/v1/otp': () => json(429, { error_code: 'over_sms_send_rate_limit', msg: 'x' }) }).create();
    await expect(busy.sendCode(phone)).rejects.toMatchObject({ code: 'rate' });
    const offline = createSupabaseAuthService({ url: 'https://x.test', publicKey: 'p', storage: memoryStore().store, fetch: async () => { throw new TypeError('offline'); } });
    await expect(offline.sendCode(phone)).rejects.toMatchObject({ code: 'network' });
  });

  it('если сервер не удалил аккаунт, вход сохраняется', async () => {
    const { create } = server({ '/auth/v1/verify': () => json(200, session), '/functions/v1/delete-account': () => json(500, {}) });
    const auth = create();
    await auth.confirmCode(phone, '123456');
    await expect(auth.deleteAccount()).rejects.toMatchObject({ code: 'unknown' });
    expect(await auth.restore()).toEqual(phone);
  });
});
