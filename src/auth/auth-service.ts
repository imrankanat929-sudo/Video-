import type { Contact } from './contact';

export type AuthErrorCode = 'code' | 'rate' | 'network' | 'unknown';

export class AuthError extends Error {
  constructor(readonly code: AuthErrorCode, cause?: unknown) {
    super(`Ошибка входа: ${code}`, { cause });
  }
}

/** Вход по одноразовому коду. Регистрация и вход — одно действие: новый контакт создаёт аккаунт. */
export interface AuthService {
  /** Контакт вошедшего пользователя или null. */
  restore(): Promise<Contact | null>;
  sendCode(contact: Contact): Promise<void>;
  confirmCode(contact: Contact, code: string): Promise<Contact>;
  signOut(): Promise<void>;
  /** Удаляет аккаунт на сервере, а не только выходит из него. */
  deleteAccount(): Promise<void>;
}
