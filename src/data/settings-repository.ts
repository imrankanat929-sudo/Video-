import { DEFAULT_CURRENCY, isCurrency } from '@/domain/currencies';
import type { CurrencyCode } from '@/domain/types';

import type { KeyValueStore } from './key-value-store';

export type ThemePreference = 'system' | 'light' | 'dark';

export type Language = 'kk' | 'ru' | 'en';

export interface Settings {
  name: string;
  language: Language;
  /** Валюта, в которой сейчас показаны баланс, аналитика и бюджеты. */
  currency: CurrencyCode;
  theme: ThemePreference;
  hideAmounts: boolean;
  /** Прятать содержимое в списке открытых приложений. */
  privacyScreen: boolean;
  demoMode: boolean;
}

export const DEFAULT_SETTINGS: Settings = {
  name: '',
  language: 'ru',
  currency: DEFAULT_CURRENCY,
  theme: 'system',
  hideAmounts: false,
  privacyScreen: true,
  demoMode: false,
};

// Ключ сохранён с прежнего названия приложения, чтобы не потерять настройки.
const KEY = 'esap/v1/settings';

function sanitize(value: unknown): Settings {
  if (typeof value !== 'object' || value === null) return DEFAULT_SETTINGS;
  const s = value as Partial<Settings>;
  return {
    name: typeof s.name === 'string' ? s.name : DEFAULT_SETTINGS.name,
    language: s.language === 'kk' || s.language === 'en' ? s.language : 'ru',
    currency: isCurrency(s.currency) ? s.currency : DEFAULT_CURRENCY,
    theme: s.theme === 'light' || s.theme === 'dark' ? s.theme : 'system',
    hideAmounts: s.hideAmounts === true,
    privacyScreen: s.privacyScreen !== false,
    demoMode: s.demoMode === true,
  };
}

export interface SettingsRepository {
  load(): Promise<Settings>;
  save(settings: Settings): Promise<void>;
}

export function createSettingsRepository(store: KeyValueStore): SettingsRepository {
  return {
    async load() {
      const json = await store.getItem(KEY);
      try {
        return sanitize(json && JSON.parse(json));
      } catch {
        return DEFAULT_SETTINGS;
      }
    },
    save: (settings) => store.setItem(KEY, JSON.stringify(settings)),
  };
}
