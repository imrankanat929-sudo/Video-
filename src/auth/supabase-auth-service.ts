import { AuthClient, isAuthApiError, isAuthRetryableFetchError, type User } from '@supabase/auth-js';

import type { SecretStore } from '@/security/secret-store';

import { AuthError, type AuthService } from './auth-service';
import type { Contact } from './contact';

interface Options {
  url: string;
  /** Публичный ключ. Секретный service_role в приложение попадать не должен никогда. */
  publicKey: string;
  storage: SecretStore;
  fetch?: typeof fetch;
}

const WRONG_CODE = new Set(['otp_expired', 'validation_failed', 'invalid_credentials']);

function toAuthError(error: unknown): AuthError {
  if (isAuthRetryableFetchError(error)) return new AuthError('network', error);
  if (isAuthApiError(error)) {
    if (error.status === 429) return new AuthError('rate', error);
    if (error.code && WRONG_CODE.has(error.code)) return new AuthError('code', error);
  }
  return new AuthError('unknown', error);
}

function contactOf(user: User): Contact {
  return user.phone
    ? { kind: 'phone', value: `+${user.phone.replace(/^\+/, '')}` }
    : { kind: 'email', value: user.email ?? '' };
}

export function createSupabaseAuthService({ url, publicKey, storage, fetch: customFetch }: Options): AuthService {
  const base = url.replace(/\/+$/, '');
  const send = customFetch ?? fetch;
  const client = new AuthClient({
    url: `${base}/auth/v1`,
    headers: { apikey: publicKey, Authorization: `Bearer ${publicKey}` },
    storageKey: 'esep.session',
    storage,
    persistSession: true,
    detectSessionInUrl: false,
    // Токен обновляется при обращении: фоновый таймер в телефоне только тратил бы заряд.
    autoRefreshToken: false,
    ...(customFetch && { fetch: customFetch }),
  });

  return {
    async restore() {
      const { data, error } = await client.getSession();
      if (error) throw toAuthError(error);
      return data.session ? contactOf(data.session.user) : null;
    },

    async sendCode({ kind, value }) {
      const { error } = await client.signInWithOtp(kind === 'phone' ? { phone: value } : { email: value });
      if (error) throw toAuthError(error);
    },

    async confirmCode({ kind, value }, code) {
      const { data, error } = await client.verifyOtp(
        kind === 'phone' ? { phone: value, token: code, type: 'sms' } : { email: value, token: code, type: 'email' },
      );
      if (error) throw toAuthError(error);
      if (!data.user) throw new AuthError('unknown');
      return contactOf(data.user);
    },

    async signOut() {
      const { error } = await client.signOut({ scope: 'local' });
      if (error) throw toAuthError(error);
    },

    async deleteAccount() {
      const { data, error } = await client.getSession();
      if (error || !data.session) throw error ? toAuthError(error) : new AuthError('unknown');
      let response: Response;
      try {
        response = await send(`${base}/functions/v1/delete-account`, {
          method: 'POST',
          headers: { apikey: publicKey, Authorization: `Bearer ${data.session.access_token}` },
        });
      } catch (cause) {
        throw new AuthError('network', cause);
      }
      if (!response.ok) throw new AuthError('unknown', response.status);
      // Аккаунта уже нет, поэтому сервер может не принять выход; важно лишь стереть сессию на устройстве.
      await client.signOut({ scope: 'local' });
    },
  };
}
