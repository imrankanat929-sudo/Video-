import type { Contact, ContactKind } from './contact';

export const AUTH_ERROR_CODES = [
  'phone', 'email', 'password', 'credentials', 'code', 'link', 'blocked', 'rate', 'network', 'unknown',
] as const;
export type AuthErrorCode = (typeof AUTH_ERROR_CODES)[number];

export class AuthError extends Error {
  constructor(readonly code: AuthErrorCode, cause?: unknown) {
    super(`Ошибка входа: ${code}`, { cause });
  }
}

export interface AuthService {
  /** Какими способами сервер может отправить код: почта, SMS или оба. */
  channels(): Promise<ContactKind[]>;
  /** Контакт вошедшего пользователя или null. */
  restore(): Promise<Contact | null>;
  /** Отправляет код и возвращает номер заявки для `confirm`. */
  register(contact: Contact, password: string): Promise<string>;
  confirm(registrationId: string, code: string): Promise<Contact>;
  login(contact: Contact, password: string): Promise<Contact>;
  /** Присылает одноразовую ссылку для нового пароля. */
  forgot(contact: Contact): Promise<void>;
  reset(token: string, password: string): Promise<void>;
  signOut(): Promise<void>;
  /** Удаляет аккаунт на сервере, а не только выходит из него. */
  deleteAccount(): Promise<void>;
}
