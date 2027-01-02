import type { SecretStore } from '@/security/secret-store';

import { AUTH_ERROR_CODES, AuthError, type AuthErrorCode, type AuthService } from './auth-service';
import type { Contact, ContactKind } from './contact';

interface Options {
  baseUrl: string;
  /**
   * Где хранить токен в приложении для телефона. В браузере null: там вход держится на cookie,
   * недоступной скриптам, поэтому даже внедрённый код не сможет её украсть.
   */
  tokens: SecretStore | null;
  fetch?: typeof fetch;
}

const TOKEN_KEY = 'esep.session';

interface SessionResponse {
  user: { kind: ContactKind; contact: string };
  token?: string;
}

const isKnown = (code: unknown): code is AuthErrorCode => (AUTH_ERROR_CODES as readonly unknown[]).includes(code);

export function createHttpAuthService({ baseUrl, tokens, fetch: customFetch }: Options): AuthService {
  const send = customFetch ?? fetch;

  const request = async <T>(method: string, path: string, data?: object): Promise<{ status: number; data: T }> => {
    const token = await tokens?.getItem(TOKEN_KEY);
    let response: Response;
    try {
      response = await send(`${baseUrl}${path}`, {
        method,
        credentials: tokens ? 'omit' : 'same-origin',
        headers: {
          ...(tokens && { 'x-esep-client': 'native' }),
          ...(token && { authorization: `Bearer ${token}` }),
          ...(data && { 'content-type': 'application/json' }),
        },
        ...(data && { body: JSON.stringify(data) }),
      });
    } catch (cause) {
      throw new AuthError('network', cause);
    }
    const result = response.status === 204 ? {} : await response.json().catch(() => ({}));
    if (!response.ok && response.status !== 401) {
      throw new AuthError(isKnown(result.error) ? result.error : response.status === 429 ? 'rate' : 'unknown');
    }
    if (result.error === 'credentials') throw new AuthError('credentials');
    return { status: response.status, data: result as T };
  };

  const open = async ({ user, token }: SessionResponse): Promise<Contact> => {
    if (tokens) {
      if (!token) throw new AuthError('unknown');
      await tokens.setItem(TOKEN_KEY, token);
    }
    return { kind: user.kind, value: user.contact };
  };
  const forgetToken = () => tokens?.removeItem(TOKEN_KEY);

  return {
    async channels() {
      return (await request<{ channels: ContactKind[] }>('GET', '/api/config')).data.channels;
    },
    async restore() {
      if (tokens && !(await tokens.getItem(TOKEN_KEY))) return null;
      const { status, data } = await request<SessionResponse>('GET', '/api/me');
      if (status === 401) {
        await forgetToken();
        return null;
      }
      return { kind: data.user.kind, value: data.user.contact };
    },
    async register({ kind, value }, password) {
      const { data } = await request<{ registrationId: string }>('POST', '/api/auth/register', {
        kind, contact: value, password, consent: true,
      });
      return data.registrationId;
    },
    async confirm(registrationId, code) {
      return open((await request<SessionResponse>('POST', '/api/auth/confirm', { registrationId, code })).data);
    },
    async login({ kind, value }, password) {
      return open((await request<SessionResponse>('POST', '/api/auth/login', { kind, contact: value, password })).data);
    },
    async forgot({ kind, value }) {
      await request('POST', '/api/auth/forgot', { kind, contact: value });
    },
    async reset(token, password) {
      await request('POST', '/api/auth/reset', { token, password });
    },
    async signOut() {
      await request('POST', '/api/auth/logout');
      await forgetToken();
    },
    async deleteAccount() {
      // 401 значит, что вход уже недействителен и аккаунт не удалён. Об этом нельзя сообщать как об успехе.
      if ((await request('DELETE', '/api/me')).status === 401) throw new AuthError('unknown');
      await forgetToken();
    },
  };
}
