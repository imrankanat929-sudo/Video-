import { CURRENCIES } from '@/domain/currencies';
import { addDays, addMonths, dateParts, startOfMonth } from '@/domain/dates';
import { MINOR_PER_UNIT } from '@/domain/money';
import type { Budget, CategoryId, CurrencyCode, IsoDate, Transaction, TransactionType } from '@/domain/types';

export type DemoTitle =
  | 'rent'
  | 'weeklyGroceries'
  | 'transitPass'
  | 'cinema'
  | 'salary'
  | 'market'
  | 'pharmacy'
  | 'englishCourse'
  | 'taxi'
  | 'clothes'
  | 'cafe'
  | 'utilities'
  | 'sideJob'
  | 'internet'
  | 'momGift'
  | 'music'
  | 'dentist'
  | 'dryCleaning';

type Template = [day: number, type: TransactionType, category: CategoryId, title: DemoTitle, tenge: number];

/** Один условный месяц. Суммы слегка меняются от месяца к месяцу, но всегда одинаково. */
const MONTH: Template[] = [
  [1, 'expense', 'home', 'rent', 160_000],
  [2, 'expense', 'groceries', 'weeklyGroceries', 18_400],
  [3, 'expense', 'transport', 'transitPass', 5_000],
  [4, 'expense', 'entertainment', 'cinema', 4_800],
  [5, 'income', 'salary', 'salary', 420_000],
  [6, 'expense', 'groceries', 'market', 12_700],
  [7, 'expense', 'health', 'pharmacy', 7_350],
  [8, 'expense', 'education', 'englishCourse', 28_000],
  [9, 'expense', 'transport', 'taxi', 2_300],
  [10, 'expense', 'groceries', 'weeklyGroceries', 16_900],
  [12, 'expense', 'shopping', 'clothes', 34_500],
  [13, 'expense', 'entertainment', 'cafe', 9_600],
  [14, 'expense', 'home', 'utilities', 21_800],
  [15, 'income', 'side_job', 'sideJob', 65_000],
  [16, 'expense', 'transport', 'taxi', 1_900],
  [17, 'expense', 'groceries', 'weeklyGroceries', 19_200],
  [19, 'expense', 'home', 'internet', 9_500],
  [20, 'expense', 'shopping', 'momGift', 15_000],
  [22, 'expense', 'entertainment', 'music', 1_990],
  [23, 'expense', 'groceries', 'market', 11_300],
  [25, 'expense', 'health', 'dentist', 25_000],
  [26, 'expense', 'transport', 'taxi', 2_700],
  [27, 'expense', 'other_expense', 'dryCleaning', 6_200],
  [28, 'expense', 'groceries', 'weeklyGroceries', 14_800],
];

const MONTHS = 8;
const VARIATION = [1, 0.92, 1.08, 0.97, 1.15, 0.88, 1.04, 0.95];

/** Условный масштаб сумм, чтобы примеры выглядели правдоподобно. Это не курсы валют. */
const SCALE: Record<CurrencyCode, number> = { KZT: 1, USD: 0.002, EUR: 0.002, RUB: 0.2, UAH: 0.1 };

/** Примеры есть в каждой валюте, чтобы в демо-режиме можно было проверить переключение. */
export function createDemoData(
  today: IsoDate,
  titles: Record<DemoTitle, string>,
): { transactions: Transaction[]; budgets: Budget[] } {
  const parts = CURRENCIES.map((currency) => createForCurrency(today, titles, currency));
  return {
    transactions: parts.flatMap((p) => p.transactions),
    budgets: parts.flatMap((p) => p.budgets),
  };
}

function createForCurrency(today: IsoDate, titles: Record<DemoTitle, string>, currency: CurrencyCode) {
  const toMinor = (tenge: number) => {
    const value = tenge * SCALE[currency];
    const step = value >= 1000 ? 10 : 1;
    return Math.max(1, Math.round(value / step) * step) * MINOR_PER_UNIT;
  };
  const transactions: Transaction[] = [];
  for (let m = 0; m < MONTHS; m++) {
    const monthStart = addMonths(startOfMonth(today), -m);
    MONTH.forEach(([day, type, categoryId, title, tenge], i) => {
      const date = addDays(monthStart, day - 1);
      if (date > today) return;
      const factor = type === 'income' ? 1 : (VARIATION[(m * 3 + i) % VARIATION.length] ?? 1);
      const stamp = `${date}T09:${String(i).padStart(2, '0')}:00.000Z`;
      transactions.push({
        id: `demo-${currency}-${dateParts(date).year}-${dateParts(date).month}-${i}`,
        type,
        categoryId,
        title: titles[title],
        amount: toMinor(tenge * factor),
        currency,
        date,
        note: '',
        createdAt: stamp,
        updatedAt: stamp,
      });
    });
  }
  const updatedAt = `${today}T00:00:00.000Z`;
  const budget = (id: Budget['id'], tenge: number): Budget => ({ id, currency, limit: toMinor(tenge), updatedAt });
  return {
    transactions,
    budgets: [
      budget('total', 450_000),
      budget('groceries', 110_000),
      budget('transport', 20_000),
      budget('entertainment', 15_000),
      budget('shopping', 60_000),
    ],
  };
}
