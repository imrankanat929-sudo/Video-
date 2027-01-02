import { readFileSync } from 'node:fs';
import { isIP } from 'node:net';
import type { DatabaseSync } from 'node:sqlite';

import cookie from '@fastify/cookie';
import rateLimit from '@fastify/rate-limit';
import fastifyStatic from '@fastify/static';
import Fastify, { type FastifyReply, type FastifyRequest } from 'fastify';

import { normalizeContact, type Contact, type ContactKind } from '../../src/auth/contact.ts';
import { isStrongPassword } from '../../src/auth/password.ts';
import { createAccounts, type Session, type User } from './accounts.ts';
import { OverloadedError } from './crypto.ts';
import { addressKey, createGuard, type EventType } from './guard.ts';
import type { Message, Messenger } from './messages.ts';

const MINUTE = 60_000;
const HOUR = 60 * MINUTE;
const COOKIE = '__Host-esep';

const LOCKED = "base-uri 'none'; form-action 'none'; frame-ancestors 'none'";
/** Скрипты — только свои файлы: внедрённый на страницу код браузер не выполнит. */
const POLICY = {
  api: "default-src 'none'; frame-ancestors 'none'",
  admin: `default-src 'none'; script-src 'self'; style-src 'self'; connect-src 'self'; ${LOCKED}`,
  // Стили react-native-web создаёт прямо на странице, поэтому для них нужен unsafe-inline.
  site: `default-src 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; font-src 'self'; connect-src 'self'; manifest-src 'self'; ${LOCKED}`,
};

interface AppOptions {
  db: DatabaseSync;
  appUrl: string;
  messenger: Messenger;
  smsPerDay: number;
  now?: () => number;
  webRoot?: string | null;
  clientIpHeader?: string | null;
  logger?: boolean;
  /** Общий лимит запросов с одного адреса в минуту. */
  requestsPerMinute?: number;
}

/** Ошибка, текст которой можно показать клиенту. Всё остальное наружу уходит как «unknown». */
class ApiError extends Error {
  readonly status: number;
  constructor(status: number, code: string) {
    super(code);
    this.status = status;
  }
}

const text = (maxLength: number) => ({ type: 'string', minLength: 1, maxLength });
const body = (properties: Record<string, object>, required = Object.keys(properties)) => ({
  body: { type: 'object', additionalProperties: false, required, properties },
});
const contactFields = { kind: { type: 'string', enum: ['email', 'phone'] }, contact: text(254) };

export async function createApp(options: AppOptions) {
  const { db, appUrl, messenger, smsPerDay, now = Date.now } = options;
  const app = Fastify({
    logger: options.logger ? { redact: ['req.headers.authorization', 'req.headers.cookie'] } : false,
    // Файлов приложение не принимает, а самый большой запрос — пара коротких полей.
    bodyLimit: 8 * 1024,
    requestTimeout: 15_000,
    ajv: { customOptions: { coerceTypes: false, removeAdditional: false } },
  });
  const guard = createGuard(db, now);
  const { clientIpHeader } = options;
  /** Обычному X-Forwarded-For верить нельзя: посетитель впишет туда что угодно и обойдёт лимиты. */
  const ipOf = (request: FastifyRequest): string => {
    const value = clientIpHeader ? request.headers[clientIpHeader] : undefined;
    return typeof value === 'string' && isIP(value) ? value : request.ip;
  };

  const send = (to: Contact, message: Message) => {
    if (to.kind === 'phone' && !guard.allow('sms:all', smsPerDay, 24 * HOUR)) {
      app.log.error('Достигнут суточный лимит SMS');
      return;
    }
    setImmediate(() => {
      messenger.send(to, message).catch((error: unknown) => app.log.error(error, 'Сообщение не отправлено'));
    });
  };
  const accounts = createAccounts({ db, appUrl, send, now });

  await app.register(cookie);
  await app.register(rateLimit, {
    max: options.requestsPerMinute ?? 120,
    timeWindow: MINUTE,
    // Файлы сайта базу не трогают, а одна страница загружает их сразу несколько.
    allowList: (request) => request.method === 'GET' && !request.url.startsWith('/api/'),
    keyGenerator: (request) => addressKey(ipOf(request)),
    errorResponseBuilder: () => new ApiError(429, 'rate'),
  });
  // Принимаем только JSON. Формы и файлы отклоняются с кодом 415.
  app.removeContentTypeParser('text/plain');

  app.addHook('onSend', async (request, reply) => {
    reply.headers({
      'content-security-policy':
        POLICY[request.url.startsWith('/api/') ? 'api' : request.url.startsWith('/admin') ? 'admin' : 'site'],
      'strict-transport-security': 'max-age=31536000',
      'permissions-policy': 'camera=(), microphone=(), geolocation=(), payment=()',
      'cross-origin-opener-policy': 'same-origin',
      'x-content-type-options': 'nosniff',
      'x-frame-options': 'DENY',
      'referrer-policy': 'no-referrer',
    });
    if (!reply.hasHeader('cache-control')) reply.header('cache-control', 'no-store');
  });

  const log = (request: FastifyRequest, type: EventType, contact = '') =>
    guard.log(type, contact, ipOf(request), request.headers['user-agent'] ?? '');

  /** Один раз за окно пишет в журнал, что лимит превышен, чтобы перебор не раздувал базу. */
  const limit = (request: FastifyRequest, key: string, max: number, windowMs: number, contact = '') => {
    if (guard.allow(key, max, windowMs)) return;
    if (guard.allow(`log:${key}`, 1, windowMs)) log(request, 'limited', contact);
    throw new ApiError(429, 'rate');
  };
  const isNative = (request: FastifyRequest) => request.headers['x-esep-client'] === 'native';

  /** Защита от запросов с чужих сайтов: браузер обязан прислать наш адрес в Origin. */
  app.addHook('onRequest', async (request) => {
    if (request.method === 'GET' || request.method === 'HEAD') return;
    const { origin } = request.headers;
    if (origin === undefined ? isNative(request) : origin === appUrl) return;
    if (guard.allow(`log:origin:${addressKey(ipOf(request))}`, 5, HOUR)) log(request, 'foreign_origin');
    throw new ApiError(403, 'forbidden');
  });

  app.setErrorHandler((error: Error & { statusCode?: number; validation?: unknown }, request, reply) => {
    if (error instanceof ApiError) return reply.code(error.status).send({ error: error.message });
    if (error instanceof OverloadedError) return reply.code(503).send({ error: 'rate' });
    const status = error.statusCode ?? 500;
    if (status >= 500) request.log.error(error);
    return reply.code(status).send({ error: status < 500 ? 'invalid' : 'unknown' });
  });

  const { webRoot } = options;
  if (webRoot) {
    await app.register(fastifyStatic, {
      root: webRoot,
      cacheControl: false,
      setHeaders: (response, path) => {
        // В именах этих файлов есть хеш содержимого, поэтому их можно хранить вечно.
        const hashed = path.includes('/_expo/static/') || path.includes('/web/assets/');
        response.header('cache-control', hashed ? 'public, max-age=31536000, immutable' : 'no-cache');
      },
    });
  }
  app.setNotFoundHandler((request, reply) => {
    // Адреса экранов обрабатывает само приложение, поэтому на них отдаём главную страницу.
    const isScreen = request.method === 'GET' && !/^\/(api|admin|_expo|assets)(\/|$)/.test(request.url);
    if (webRoot && isScreen) return reply.sendFile('index.html');
    return reply.code(404).send({ error: 'not_found' });
  });

  const tokenOf = (request: FastifyRequest): string | undefined => {
    const header = request.headers.authorization;
    return header?.startsWith('Bearer ') ? header.slice(7) : request.cookies[COOKIE];
  };
  const requireUser = (request: FastifyRequest): User => {
    const token = tokenOf(request);
    const user = token ? accounts.authenticate(token) : null;
    if (!user) throw new ApiError(401, 'unauthorized');
    return user;
  };
  const requireAdmin = (request: FastifyRequest): User => {
    const token = tokenOf(request);
    const user = token ? accounts.authenticate(token) : null;
    if (user?.role === 'admin') return user;
    if (guard.allow(`log:admin:${addressKey(ipOf(request))}`, 5, HOUR)) log(request, 'admin_denied', user?.contact);
    // Не подсказываем, что здесь есть панель администратора.
    throw new ApiError(404, 'not_found');
  };

  /** В браузере токен недоступен скриптам (HttpOnly); приложению он нужен для защищённого хранилища. */
  const respondWithSession = (request: FastifyRequest, reply: FastifyReply, session: Session) => {
    const user = { kind: session.user.kind, contact: session.user.contact };
    if (isNative(request)) return { user, token: session.token };
    reply.setCookie(COOKIE, session.token, {
      path: '/',
      httpOnly: true,
      secure: true,
      sameSite: 'strict',
      expires: new Date(session.expiresAt),
    });
    return { user };
  };
  const readContact = (kind: ContactKind, value: string): Contact => {
    if (!messenger.channels.includes(kind)) throw new ApiError(400, 'channel');
    const contact = normalizeContact(kind, value);
    if (!contact) throw new ApiError(400, kind);
    return contact;
  };

  app.get('/api/health', async () => ({ ok: true }));
  app.get('/api/config', async () => ({ channels: messenger.channels }));

  app.post<{ Body: { kind: ContactKind; contact: string; password: string; consent: true } }>(
    '/api/auth/register',
    { schema: body({ ...contactFields, password: text(1024), consent: { const: true } }) },
    async (request, reply) => {
      const contact = readContact(request.body.kind, request.body.contact);
      if (!isStrongPassword(request.body.password, contact.value)) throw new ApiError(400, 'password');
      limit(request, `register:ip:${addressKey(ipOf(request))}`, 10, HOUR, contact.value);
      limit(request, `register:to:${contact.value}`, 3, HOUR, contact.value);
      return reply.code(202).send({ registrationId: await accounts.register(contact, request.body.password) });
    },
  );

  app.post<{ Body: { registrationId: string; code: string } }>(
    '/api/auth/confirm',
    { schema: body({ registrationId: text(64), code: { type: 'string', pattern: '^[0-9]{6}$' } }) },
    async (request, reply) => {
      limit(request, `confirm:ip:${addressKey(ipOf(request))}`, 30, 15 * MINUTE);
      const session = accounts.confirm(request.body.registrationId, request.body.code);
      if (!session) {
        log(request, 'code_wrong');
        throw new ApiError(400, 'code');
      }
      log(request, 'registered', session.user.contact);
      return respondWithSession(request, reply, session);
    },
  );

  app.post<{ Body: { kind: ContactKind; contact: string; password: string } }>(
    '/api/auth/login',
    { schema: body({ ...contactFields, password: text(1024) }) },
    async (request, reply) => {
      const contact = normalizeContact(request.body.kind, request.body.contact);
      if (!contact) throw new ApiError(400, request.body.kind);
      const ip = addressKey(ipOf(request));
      // Пара «адрес + аккаунт» ограничена строго, сам аккаунт — мягче, чтобы чужой перебор не запер владельца.
      const pair = `login:${ip}:${contact.value}`;
      limit(request, pair, 5, 15 * MINUTE, contact.value);
      limit(request, `login:ip:${ip}`, 30, 15 * MINUTE, contact.value);
      limit(request, `login:to:${contact.value}`, 50, HOUR, contact.value);
      const result = await accounts.login(contact.value, request.body.password);
      if (typeof result === 'string') {
        log(request, result === 'blocked' ? 'login_blocked' : 'login_wrong', contact.value);
        throw new ApiError(result === 'blocked' ? 403 : 401, result === 'blocked' ? 'blocked' : 'credentials');
      }
      guard.forgive(pair);
      log(request, 'login', contact.value);
      return respondWithSession(request, reply, result);
    },
  );

  app.post<{ Body: { kind: ContactKind; contact: string } }>(
    '/api/auth/forgot',
    { schema: body(contactFields) },
    async (request, reply) => {
      const contact = readContact(request.body.kind, request.body.contact);
      limit(request, `forgot:ip:${addressKey(ipOf(request))}`, 10, HOUR, contact.value);
      limit(request, `forgot:to:${contact.value}`, 3, HOUR, contact.value);
      log(request, 'reset_requested', contact.value);
      accounts.requestReset(contact);
      return reply.code(202).send({});
    },
  );

  app.post<{ Body: { token: string; password: string } }>(
    '/api/auth/reset',
    { schema: body({ token: text(64), password: text(1024) }) },
    async (request) => {
      limit(request, `reset:ip:${addressKey(ipOf(request))}`, 20, 15 * MINUTE);
      // Слабый пароль отклоняем до проверки ссылки, чтобы она не сгорела зря.
      if (!isStrongPassword(request.body.password)) throw new ApiError(400, 'password');
      const user = await accounts.reset(request.body.token, request.body.password);
      if (!user) {
        log(request, 'reset_invalid');
        throw new ApiError(400, 'link');
      }
      log(request, 'reset_done', user.contact);
      return {};
    },
  );

  app.get('/api/me', async (request) => {
    const user = requireUser(request);
    return { user: { kind: user.kind, contact: user.contact } };
  });

  const clearCookie = (reply: FastifyReply) => reply.clearCookie(COOKIE, { path: '/', secure: true });

  app.post('/api/auth/logout', async (request, reply) => {
    const token = tokenOf(request);
    if (token) accounts.logout(token);
    return clearCookie(reply).code(204).send();
  });

  app.delete('/api/me', async (request, reply) => {
    const user = requireUser(request);
    accounts.remove(user);
    log(request, 'account_deleted', user.contact);
    return clearCookie(reply).code(204).send();
  });

  app.get<{ Querystring: { search?: string; offset?: string } }>('/api/admin/users', async (request) => {
    requireAdmin(request);
    const { search = '', offset = '0' } = request.query;
    return { users: accounts.list(String(search).slice(0, 100), Math.max(0, Number.parseInt(offset, 10) || 0)) };
  });

  app.get<{ Querystring: { all?: string; before?: string } }>('/api/admin/events', async (request) => {
    requireAdmin(request);
    const before = Number.parseInt(request.query.before ?? '', 10);
    return { events: guard.events(request.query.all !== '1', before > 0 ? before : Number.MAX_SAFE_INTEGER) };
  });

  app.post<{ Params: { id: string }; Body: { blocked: boolean } }>(
    '/api/admin/users/:id/blocked',
    // Сначала права, потом разбор тела: чужим не видно даже, какой формат здесь ожидается.
    { preValidation: async (request) => void requireAdmin(request), schema: body({ blocked: { type: 'boolean' } }) },
    async (request) => {
      const user = accounts.setBlocked(request.params.id, request.body.blocked);
      if (!user) throw new ApiError(404, 'not_found');
      log(request, request.body.blocked ? 'user_blocked' : 'user_unblocked', user.contact);
      return {};
    },
  );

  // Сама страница секретов не содержит; данные отдают только запросы выше.
  for (const [path, file, type] of [
    ['/admin', 'index.html', 'text/html; charset=utf-8'],
    ['/admin/admin.js', 'admin.js', 'text/javascript; charset=utf-8'],
    ['/admin/admin.css', 'admin.css', 'text/css; charset=utf-8'],
  ] as const) {
    const content = readFileSync(new URL(`../admin/${file}`, import.meta.url));
    app.get(path, (_request, reply) => reply.type(type).send(content));
  }

  return { app, accounts };
}
