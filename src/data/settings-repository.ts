import type { KeyValueStore } from './key-value-store';

export type ThemePreference = 'system' | 'light' | 'dark';

export interface Settings {
  name: string;
  theme: ThemePreference;
  hideAmounts: boolean;
  demoMode: boolean;
}

export const DEFAULT_SETTINGS: Settings = {
  name: '',
  theme: 'system',
  hideAmounts: false,
  demoMode: false,
};

const KEY = 'esap/v1/settings';

function sanitize(value: unknown): Settings {
  if (typeof value !== 'object' || value === null) return DEFAULT_SETTINGS;
  const s = value as Partial<Settings>;
  return {
    name: typeof s.name === 'string' ? s.name : DEFAULT_SETTINGS.name,
    theme: s.theme === 'light' || s.theme === 'dark' ? s.theme : 'system',
    hideAmounts: s.hideAmounts === true,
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
