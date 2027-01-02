import { Platform } from 'react-native';
import { create } from 'zustand';

import { secretStore } from '@/security/secret-store';

import { createHttpAuthService } from './http-auth-service';
import type { Contact } from './contact';

// Имя переменной написано целиком: сборщик подставляет значение только в такой записи.
// «/» означает тот же адрес, с которого открыт сайт.
const apiUrl = process.env.EXPO_PUBLIC_API_URL;

/** Без адреса сервера вход не подключён, и экран честно об этом говорит. */
export const authService = apiUrl
  ? createHttpAuthService({ baseUrl: apiUrl.replace(/\/+$/, ''), tokens: Platform.OS === 'web' ? null : secretStore })
  : null;

export const useAccount = create<{ contact: Contact | null }>()(() => ({ contact: null }));

/** Выход только на этом устройстве; нужен, когда данные стирают с экрана кода. */
export async function forgetAccount() {
  if (!useAccount.getState().contact) return;
  await authService?.signOut();
  useAccount.setState({ contact: null });
}

export async function restoreAccount() {
  if (!authService) return;
  try {
    useAccount.setState({ contact: await authService.restore() });
  } catch (error) {
    // Без связи приложение работает дальше: записи хранятся на устройстве.
    console.warn('Не удалось восстановить вход', error);
  }
}
