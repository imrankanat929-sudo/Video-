import assert from 'node:assert/strict';
import { mkdirSync, mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { test } from 'node:test';
import { setImmediate as tick } from 'node:timers/promises';

import type { Contact, ContactKind } from '../../src/auth/contact.ts';
import { createApp } from '../src/app.ts';
import { readConfig } from '../src/config.ts';
import { openDatabase } from '../src/database.ts';
import { addressKey, maskContact } from '../src/guard.ts';
import type { Message } from '../src/messages.ts';

const APP = 'https://esep.test';
const PASSWORD = 'синий-Кит-42-волна';
const MAIL = 'asel@example.com';

async function setup(options: { channels?: ContactKind[]; requestsPerMinute?: number; smsPerDay?: number; clientIpHeader?: string; webRoot?: string } = {}) {
  const db = openDatabase(':memory:');
  const sent: { to: Contact; message: Message }[] = [];
  const clock = { now: 1_800_000_000_000 };
  const { app, accounts } = await createApp({
    db,
    appUrl: APP,
    messenger: { channels: options.channels ?? ['email'], send: async (to, message) => void sent.push({ to, message }) },
    smsPerDay: options.smsPerDay ?? 100,
    now: () => clock.now,
    clientIpHeader: options.clientIpHeader,
    webRoot: options.webRoot,
    requestsPerMinute: options.requestsPerMinute ?? 10_000,
  });
  const call = async (method: 'GET' | 'POST' | 'DELETE', url: string, payload?: object, headers: Record<string, string> = {}, ip = '203.0.113.1') => {
    const response = await app.inject({
      method, url, remoteAddress: ip,
      headers: { ...(method !== 'GET' && !('x-esep-client' in headers) && { origin: APP }), ...headers },
      ...(payload && { payload }),
    });
    await tick();
    await tick();
    return { status: response.statusCode, body: response.body ? (response.headers['content-type']?.toString().includes('json') ? response.json() : response.body) : null, headers: response.headers, cookie: response.cookies[0] };
  };
  const codeFrom = () => /\d{6}/.exec(sent.at(-1)?.message.text ?? '')?.[0] ?? '';
  const signUp = async (contact = MAIL, password = PASSWORD) => {
    const started = await call('POST', '/api/auth/register', { kind: 'email', contact, password, consent: true });
    assert.equal(started.status, 202);
    const done = await call('POST', '/api/auth/confirm', { registrationId: started.body.registrationId, code: codeFrom() });
    assert.equal(done.status, 200);
    return { cookie: `${done.cookie?.name}=${done.cookie?.value}` };
  };
  const login = (password = PASSWORD, contact = MAIL, ip?: string) =>
    call('POST', '/api/auth/login', { kind: 'email', contact, password }, {}, ip);
  const resetToken = () => /#([\w-]+)/.exec(sent.findLast((m) => m.message.text.includes('/reset#'))?.message.text ?? '')?.[1] ?? '';
  return { db, sent, clock, app, accounts, call, codeFrom, signUp, login, resetToken };
}

test('регистрация с кодом, вход, выход; cookie закрыт от скриптов', async () => {
  const s = await setup();
  const session = await s.signUp(' Asel@Example.com ');
  assert.deepEqual((await s.call('GET', '/api/me', undefined, session)).body, { user: { kind: 'email', contact: MAIL } });

  const signedIn = await s.login();
  assert.equal(signedIn.cookie?.name, '__Host-esep');
  assert.deepEqual([signedIn.cookie?.httpOnly, signedIn.cookie?.secure, signedIn.cookie?.sameSite, signedIn.cookie?.path], [true, true, 'Strict', '/']);
  assert.equal(signedIn.body.token, undefined);

  await s.call('POST', '/api/auth/logout', undefined, session);
  assert.equal((await s.call('GET', '/api/me', undefined, session)).status, 401);
});

test('в базе нет паролей, кодов, ссылок и токенов в открытом виде', async () => {
  const s = await setup();
  const session = await s.signUp();
  await s.call('POST', '/api/auth/register', { kind: 'email', contact: 'new@example.com', password: PASSWORD, consent: true });
  const code = s.codeFrom();
  await s.call('POST', '/api/auth/forgot', { kind: 'email', contact: MAIL });
  const dump = JSON.stringify(['users', 'registrations', 'resets', 'sessions'].map((t) => s.db.prepare(`SELECT * FROM ${t}`).all()));
  for (const secret of [PASSWORD, `"${code}"`, s.resetToken(), session.cookie.split('=')[1] ?? '?']) assert.ok(!dump.includes(secret));
  assert.match(dump, /scrypt\$32768\$8\$3\$/);
});

test('приложение получает токен только с заголовком native', async () => {
  const s = await setup();
  await s.signUp();
  const native = await s.call('POST', '/api/auth/login', { kind: 'email', contact: MAIL, password: PASSWORD }, { 'x-esep-client': 'native' });
  assert.equal(native.cookie, undefined);
  assert.equal((await s.call('GET', '/api/me', undefined, { authorization: `Bearer ${native.body.token}` })).status, 200);
});

test('ответы не выдают, есть ли аккаунт', async () => {
  const s = await setup();
  await s.signUp();
  const taken = await s.call('POST', '/api/auth/register', { kind: 'email', contact: MAIL, password: PASSWORD, consent: true });
  const free = await s.call('POST', '/api/auth/register', { kind: 'email', contact: 'x@example.com', password: PASSWORD, consent: true });
  assert.deepEqual([taken.status, Object.keys(taken.body)], [free.status, Object.keys(free.body)]);
  const before = s.sent.length;
  const unknown = await s.call('POST', '/api/auth/forgot', { kind: 'email', contact: 'nobody@example.com' });
  assert.equal(s.sent.length, before);
  const known = await s.call('POST', '/api/auth/forgot', { kind: 'email', contact: MAIL });
  assert.deepEqual([unknown.status, unknown.body], [known.status, known.body]);
  assert.deepEqual((await s.login('не-тот-пароль-1')).body, (await s.login('не-тот-пароль-1', 'nobody@example.com')).body);
});

test('чужая заявка на ту же почту не подставляет свой пароль', async () => {
  const s = await setup();
  const victim = await s.call('POST', '/api/auth/register', { kind: 'email', contact: MAIL, password: PASSWORD, consent: true });
  const victimCode = s.codeFrom();
  const attacker = await s.call('POST', '/api/auth/register', { kind: 'email', contact: MAIL, password: 'пароль-злодея-77', consent: true });
  if (s.codeFrom() !== victimCode) assert.equal((await s.call('POST', '/api/auth/confirm', { registrationId: attacker.body.registrationId, code: victimCode })).status, 400);
  assert.equal((await s.call('POST', '/api/auth/confirm', { registrationId: victim.body.registrationId, code: victimCode })).status, 200);
  assert.equal((await s.login('пароль-злодея-77')).status, 401);
  assert.equal((await s.login()).status, 200);
});

test('код: пять попыток и 15 минут', async () => {
  const s = await setup();
  const start = async (contact: string) => (await s.call('POST', '/api/auth/register', { kind: 'email', contact, password: PASSWORD, consent: true })).body.registrationId as string;
  const id = await start('a1@example.com');
  const code = s.codeFrom();
  const wrong = code === '000000' ? '111111' : '000000';
  for (let i = 0; i < 5; i++) assert.equal((await s.call('POST', '/api/auth/confirm', { registrationId: id, code: wrong })).status, 400);
  assert.equal((await s.call('POST', '/api/auth/confirm', { registrationId: id, code })).status, 400);
  const late = await start('a2@example.com');
  s.clock.now += 15 * 60_000;
  assert.equal((await s.call('POST', '/api/auth/confirm', { registrationId: late, code: s.codeFrom() })).status, 400);
});

test('ссылка для пароля: одноразовая, срочная, новая отменяет старую, сессии закрываются', async () => {
  const s = await setup();
  const session = await s.signUp();
  const ask = () => s.call('POST', '/api/auth/forgot', { kind: 'email', contact: MAIL });
  await ask();
  const first = s.resetToken();
  await ask();
  const second = s.resetToken();
  const change = (token: string, password = 'новый-Пароль-2027') => s.call('POST', '/api/auth/reset', { token, password });
  assert.equal((await change(first)).body.error, 'link');
  assert.equal((await change(second, 'qwerty123456')).body.error, 'password');
  // Два одновременных запроса с одной ссылкой: сработать должен только один.
  const results = await Promise.all([change(second), change(second)]);
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 400]);
  assert.equal((await change(second)).status, 400);
  assert.equal((await s.call('GET', '/api/me', undefined, session)).status, 401);
  assert.equal((await s.login()).status, 401);
  assert.equal((await s.login('новый-Пароль-2027')).status, 200);
  await ask();
  s.clock.now += 30 * 60_000;
  assert.equal((await change(s.resetToken())).status, 400);
});

test('перебор пароля останавливается и попадает в журнал, владелец с другого адреса входит', async () => {
  const s = await setup();
  await s.signUp();
  for (let i = 0; i < 5; i++) assert.equal((await s.login(`неверный-пароль-${i}`)).status, 401);
  assert.equal((await s.login()).status, 429);
  assert.equal((await s.login(PASSWORD, MAIL, '198.51.100.7')).status, 200);
  const types = (s.db.prepare('SELECT type, contact FROM events').all() as { type: string; contact: string }[]);
  assert.equal(types.filter((e) => e.type === 'login_wrong').length, 5);
  assert.ok(types.some((e) => e.type === 'limited' && e.contact === 'as***@example.com'));
  s.clock.now += 15 * 60_000;
  assert.equal((await s.login()).status, 200);
});

test('админка: только администратор, роль нельзя назначить запросом', async () => {
  const s = await setup();
  const user = await s.signUp();
  for (const path of ['/api/admin/users', '/api/admin/events']) {
    assert.equal((await s.call('GET', path)).status, 404);
    assert.equal((await s.call('GET', path, undefined, user)).status, 404);
  }
  assert.equal((await s.call('POST', '/api/admin/users/x/blocked', { blocked: true }, user)).status, 404);
  assert.equal((await s.call('POST', '/api/auth/register', { kind: 'email', contact: 'z@example.com', password: PASSWORD, consent: true, role: 'admin' })).status, 400);

  await s.signUp('boss@example.com');
  assert.equal(s.accounts.setRole('boss@example.com', 'admin'), true);
  const boss = await s.login(PASSWORD, 'boss@example.com');
  const admin = { cookie: `${boss.cookie?.name}=${boss.cookie?.value}` };
  const { users } = (await s.call('GET', '/api/admin/users', undefined, admin)).body;
  assert.equal(users.length, 2);
  assert.ok(!JSON.stringify(users).includes('scrypt'));
  const target = users.find((u: { contact: string }) => u.contact === MAIL);
  assert.equal((await s.call('POST', `/api/admin/users/${target.id}/blocked`, { blocked: true }, admin)).status, 200);
  assert.equal((await s.call('GET', '/api/me', undefined, user)).status, 401);
  assert.equal((await s.login()).status, 403);
  const { events } = (await s.call('GET', '/api/admin/events', undefined, admin)).body;
  assert.ok(events.some((e: { type: string }) => e.type === 'admin_denied'));

  s.accounts.setRole('boss@example.com', 'user');
  assert.equal((await s.call('GET', '/api/admin/users', undefined, admin)).status, 404);
  const again = await s.login(PASSWORD, 'boss@example.com');
  assert.equal((await s.call('GET', '/api/admin/users', undefined, { cookie: `${again.cookie?.name}=${again.cookie?.value}` })).status, 404);
  s.accounts.setRole('boss@example.com', 'admin');
  const short = await s.login(PASSWORD, 'boss@example.com');
  s.clock.now += 12 * 60 * 60_000;
  assert.equal((await s.call('GET', '/api/me', undefined, { cookie: `${short.cookie?.name}=${short.cookie?.value}` })).status, 401);
});

test('чужой сайт, формы, файлы, большие и лишние данные отклоняются', async () => {
  const s = await setup();
  const session = await s.signUp();
  for (const headers of [{ origin: 'https://evil.test' }, { origin: 'null' }, { origin: 'https://evil.test', 'x-esep-client': 'native' }]) {
    const response = await s.app.inject({ method: 'DELETE', url: '/api/me', headers: { ...session, ...headers } });
    assert.equal(response.statusCode, 403);
  }
  assert.equal((await s.app.inject({ method: 'POST', url: '/api/auth/logout', headers: session })).statusCode, 403);
  assert.equal((await s.call('GET', '/api/me', undefined, session)).status, 200);
  for (const type of ['multipart/form-data; boundary=x', 'application/x-www-form-urlencoded', 'text/plain', 'image/png']) {
    const response = await s.app.inject({ method: 'POST', url: '/api/auth/login', headers: { origin: APP, 'content-type': type }, payload: 'a=b' });
    assert.equal(response.statusCode, 415);
  }
  assert.equal((await s.login('я'.repeat(9000))).status, 413);
  assert.equal((await s.call('POST', '/api/auth/login', { kind: 'email', contact: { $ne: '' }, password: PASSWORD })).status, 400);
  assert.equal((await s.login("' OR 1=1 --")).status, 401);
});

test('общий лимит запросов и подмена адреса', async () => {
  const s = await setup({ requestsPerMinute: 3 });
  for (let i = 0; i < 3; i++) assert.equal((await s.call('GET', '/api/health')).status, 200);
  const limited = await s.call('GET', '/api/health', undefined, { 'x-forwarded-for': '9.9.9.9' });
  assert.deepEqual([limited.status, limited.body], [429, { error: 'rate' }]);

  // Заголовок хостинга принимаем, только когда он назван в настройках, и только с настоящим адресом.
  const hosted = await setup({ requestsPerMinute: 1, clientIpHeader: 'cf-connecting-ip' });
  const from = async (ip: string) => (await hosted.call('GET', '/api/health', undefined, { 'cf-connecting-ip': ip })).status;
  assert.deepEqual([await from('9.9.9.9'), await from('9.9.9.9'), await from('8.8.8.8')], [200, 429, 200]);
  assert.deepEqual([await from('xx-1'), await from('xx-2')], [200, 429]);
});

test('телефон: только при подключённых SMS и с общим суточным пределом', async () => {
  const off = await setup();
  const body = (n: number) => ({ kind: 'phone', contact: `870112345${n}0`, password: PASSWORD, consent: true });
  assert.equal((await off.call('POST', '/api/auth/register', body(1))).body.error, 'channel');
  const on = await setup({ channels: ['phone'], smsPerDay: 2 });
  for (const n of [1, 2, 3]) assert.equal((await on.call('POST', '/api/auth/register', body(n))).status, 202);
  assert.deepEqual(on.sent.map((m) => m.to.value), ['+77011234510', '+77011234520']);
});

test('удаление аккаунта стирает его и сессии', async () => {
  const s = await setup();
  const session = await s.signUp();
  assert.equal((await s.call('DELETE', '/api/me', undefined, session)).status, 204);
  assert.equal((await s.login()).status, 401);
  for (const table of ['users', 'sessions']) assert.equal(s.db.prepare(`SELECT * FROM ${table}`).all().length, 0);
});

test('заголовки защиты и настройки', async () => {
  const s = await setup();
  const page = await s.call('GET', '/admin');
  assert.match(String(page.headers['content-security-policy']), /script-src 'self';/);
  assert.equal(page.headers['x-frame-options'], 'DENY');
  const good = { APP_URL: 'https://esep.kz/', SMTP_HOST: 'smtp', SMTP_USER: 'u', SMTP_PASSWORD: 'p', SMTP_FROM: 'ESEP <a@b.kz>' };
  assert.equal(readConfig(good).appUrl, 'https://esep.kz');
  assert.throws(() => readConfig({ ...good, APP_URL: 'http://esep.kz' }), /https/);
  const { APP_URL: _, ...hosted } = good;
  assert.equal(readConfig({ ...hosted, RENDER_EXTERNAL_URL: 'https://esep.onrender.com' }).appUrl, 'https://esep.onrender.com');
  assert.throws(() => readConfig({ APP_URL: 'https://esep.kz' }), /SMTP/);
  assert.throws(() => readConfig({ ...good, SMTP_PASSWORD: '' }), /SMTP_PASSWORD/);
  assert.equal(addressKey('2001:db8::1'), '2001:db8:0:0::/64');
  assert.equal(addressKey('2001:db8:0:0:9::1'), '2001:db8:0:0::/64');
  assert.equal(maskContact('+77011234567'), '+7701***67');
});

test('сайт: экраны, файлы и запрет выхода из папки', async () => {
  const webRoot = mkdtempSync(`${tmpdir()}/web-`);
  writeFileSync(`${webRoot}/index.html`, 'главная');
  mkdirSync(`${webRoot}/_expo/static`, { recursive: true });
  writeFileSync(`${webRoot}/_expo/static/a.js`, '1');
  writeFileSync(`${webRoot}/.env`, 'секрет');
  const s = await setup({ webRoot });
  for (const url of ['/', '/history', '/transaction/1']) {
    const page = await s.call('GET', url);
    assert.deepEqual([page.status, page.body, page.headers['cache-control']], [200, 'главная', 'no-cache']);
    assert.match(String(page.headers['content-security-policy']), /script-src 'self';/);
  }
  assert.match(String((await s.call('GET', '/_expo/static/a.js')).headers['cache-control']), /immutable/);
  for (const url of ['/_expo/static/no.js', '/api/no']) assert.equal((await s.call('GET', url)).status, 404);
  for (const url of ['/.env', '/../../etc/passwd', '/..%2f..%2fetc%2fpasswd']) {
    assert.ok(!/секрет|root:/.test(String((await s.call('GET', url)).body)));
  }
});
