import type { Language } from '@/data/settings-repository';
import { useFinance } from '@/state/finance';

import { en } from './en';
import { kk } from './kk';
import { ru, type Dictionary } from './ru';

export type { Dictionary };

export const dictionaries: Record<Language, Dictionary> = { kk, ru, en };

export const LANGUAGES: readonly Language[] = ['kk', 'ru', 'en'];

/** Экраны получают тексты только через этот хук, поэтому смена языка действует сразу и везде. */
export function useStrings(): Dictionary {
  return dictionaries[useFinance((s) => s.settings.language)];
}
