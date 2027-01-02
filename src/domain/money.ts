import { CURRENCY_SYMBOLS } from './currencies';
import type { CurrencyCode } from './types';

export const MINOR_PER_UNIT = 100;
/** 999 999 999 — с запасом для личных финансов и далеко от предела точности чисел. */
export const MAX_AMOUNT = 999_999_999 * MINOR_PER_UNIT;

const NBSP = '\u00A0';
const MINUS = '\u2212';

/**
 * Разбирает пользовательский ввод («12 500», «99,90») в мелкие единицы.
 * Возвращает null, если это не положительная сумма в допустимых пределах.
 */
export function parseAmount(input: string): number | null {
  const normalized = input.replace(/[\s₸$€₽₴]/g, '').replace(',', '.');
  const match = /^(\d+)(?:\.(\d{0,2}))?$/.exec(normalized);
  if (!match) return null;
  const minor = Number(match[1]) * MINOR_PER_UNIT + Number((match[2] ?? '').padEnd(2, '0'));
  return minor > 0 && minor <= MAX_AMOUNT ? minor : null;
}

function groupThousands(digits: string): string {
  return digits.replace(/\B(?=(\d{3})+(?!\d))/g, NBSP);
}

/** Приводит ввод к виду «12 500,5» по мере набора, отбрасывая недопустимые символы. */
export function formatAmountInput(raw: string): string {
  const cleaned = raw.replace(/\./g, ',').replace(/[^\d,]/g, '');
  const comma = cleaned.indexOf(',');
  const whole = (comma < 0 ? cleaned : cleaned.slice(0, comma)).replace(/^0+(?=\d)/, '').slice(0, 9);
  const grouped = groupThousands(whole);
  if (comma < 0) return grouped;
  return `${grouped || '0'},${cleaned.slice(comma + 1).replace(/,/g, '').slice(0, 2)}`;
}

/** Сумма для поля ввода при редактировании. */
export function amountToInput(minor: number): string {
  const cents = minor % MINOR_PER_UNIT;
  const whole = groupThousands(String(Math.trunc(minor / MINOR_PER_UNIT)));
  return cents === 0 ? whole : `${whole},${String(cents).padStart(2, '0')}`;
}

/** «12 500 ₸»; копейки показываются, только если они есть. `signed` добавляет «+» к положительным. */
export function formatMoney(
  minor: number,
  currency: CurrencyCode,
  options: { signed?: boolean } = {},
): string {
  const rounded = Math.round(minor);
  const sign = rounded < 0 ? MINUS : options.signed && rounded > 0 ? '+' : '';
  return `${sign}${amountToInput(Math.abs(rounded))}${NBSP}${CURRENCY_SYMBOLS[currency]}`;
}

/** Средние и прочие производные величины показываем без копеек: точность там мнимая. */
export function formatMoneyRounded(minor: number, currency: CurrencyCode): string {
  return formatMoney(Math.round(minor / MINOR_PER_UNIT) * MINOR_PER_UNIT, currency);
}

/** Короткая запись для осей и плиток: «950», «12,5 тыс», «1,2 млн». */
export function formatCompact(minor: number, units: { thousand: string; million: string }): string {
  const value = Math.abs(minor) / MINOR_PER_UNIT;
  const sign = minor < 0 ? MINUS : '';
  const short = (n: number) =>
    groupThousands(String(n >= 100 ? Math.round(n) : Math.round(n * 10) / 10)).replace('.', ',');
  // 999 950 округлилось бы до «1000 тыс», поэтому порог миллиона чуть ниже.
  if (value >= 999_500) return `${sign}${short(value / 1_000_000)}${NBSP}${units.million}`;
  if (value >= 10_000) return `${sign}${short(value / 1_000)}${NBSP}${units.thousand}`;
  return `${sign}${groupThousands(String(Math.round(value)))}`;
}
