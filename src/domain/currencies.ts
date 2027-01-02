import type { CurrencyCode } from './types';

export const DEFAULT_CURRENCY: CurrencyCode = 'KZT';

export const CURRENCIES: readonly CurrencyCode[] = ['KZT', 'USD', 'EUR', 'RUB', 'UAH'];

export const CURRENCY_SYMBOLS: Record<CurrencyCode, string> = {
  KZT: '₸',
  USD: '$',
  EUR: '€',
  RUB: '₽',
  UAH: '₴',
};

export function isCurrency(value: unknown): value is CurrencyCode {
  return (CURRENCIES as readonly unknown[]).includes(value);
}

/** Валюты учитываются раздельно: без курса складывать тенге с долларами нельзя. */
export function inCurrency<T extends { currency: CurrencyCode }>(
  items: readonly T[],
  currency: CurrencyCode,
): T[] {
  return items.filter((item) => item.currency === currency);
}
