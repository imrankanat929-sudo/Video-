import { create } from 'zustand';

import { secretStore } from '@/security/secret-store';

import type { AuthService } from './auth-service';
import type { Contact } from './contact';

// Имена переменных написаны целиком: сборщик подставляет значения только в такой записи.
const url = process.env.EXPO_PUBLIC_SUPABASE_URL;
const publicKey = process.env.EXPO_PUBLIC_SUPABASE_ANON_KEY;

/** Без адреса и публичного ключа сервера вход не подключён, и экран честно об этом говорит. */
export const authConfigured = Boolean(url && publicKey);

let service: Promise<AuthService> | undefined;

/** Клиент входа загружается, только когда он действительно нужен. */
export function authService(): Promise<AuthService> {
  if (!url || !publicKey) return Promise.reject(new Error('Вход не подключён'));
  service ??= import('./supabase-auth-service').then(({ createSupabaseAuthService }) =>
    createSupabaseAuthService({ url, publicKey, storage: secretStore }),
  );
  return service;
}

export const useAccount = create<{ contact: Contact | null }>()(() => ({ contact: null }));

/** Выход только на этом устройстве; нужен, когда данные стирают с экрана кода. */
export async function forgetAccount() {
  if (!authConfigured) return;
  await (await authService()).signOut();
  useAccount.setState({ contact: null });
}

export async function restoreAccount() {
  if (!authConfigured) return;
  try {
    useAccount.setState({ contact: await (await authService()).restore() });
  } catch (error) {
    // Без связи приложение работает дальше: записи хранятся на устройстве.
    console.warn('Не удалось восстановить вход', error);
  }
}
