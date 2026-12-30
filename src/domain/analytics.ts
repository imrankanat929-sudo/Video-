import { EXPENSE_CATEGORIES } from './categories';
import { addDays, addMonths, daysBetween, endOfMonth, startOfMonth, startOfWeek } from './dates';
import type { ExpenseCategoryId, IsoDate, Transaction } from './types';

export type PeriodKind = 'week' | 'month' | 'year';

/** Диапазон дат, обе границы включены. */
export interface DateRange {
  from: IsoDate;
  to: IsoDate;
}

export interface Totals {
  income: number;
  expense: number;
}

export interface Bucket extends DateRange, Totals {}

export interface CategoryShare {
  categoryId: ExpenseCategoryId;
  amount: number;
  /** Доля от всех расходов периода, 0…1. */
  share: number;
}

export function inRange(transactions: readonly Transaction[], range: DateRange): Transaction[] {
  return transactions.filter((t) => t.date >= range.from && t.date <= range.to);
}

export function sumTotals(transactions: readonly Transaction[]): Totals {
  const totals: Totals = { income: 0, expense: 0 };
  for (const t of transactions) totals[t.type] += t.amount;
  return totals;
}

export function calculateBalance(transactions: readonly Transaction[]): number {
  const { income, expense } = sumTotals(transactions);
  return income - expense;
}

/** Календарный период, содержащий `anchor`, со сдвигом: −1 — предыдущий, 0 — текущий. */
export function getPeriod(kind: PeriodKind, anchor: IsoDate, offset = 0): DateRange {
  if (kind === 'week') {
    const from = addDays(startOfWeek(anchor), offset * 7);
    return { from, to: addDays(from, 6) };
  }
  if (kind === 'month') {
    const from = addMonths(anchor, offset);
    return { from, to: endOfMonth(from) };
  }
  const year = Number(anchor.slice(0, 4)) + offset;
  return { from: `${year}-01-01`, to: `${year}-12-31` };
}

/**
 * С чем честно сравнивать выбранный период. Завершённый — с предыдущим целиком; текущий —
 * с таким же числом первых дней предыдущего, иначе начало месяца всегда выглядело бы «экономией».
 */
export function getComparisonRange(
  kind: PeriodKind,
  anchor: IsoDate,
  offset: number,
  today: IsoDate,
): DateRange & { partial: boolean } {
  const current = getPeriod(kind, anchor, offset);
  const previous = getPeriod(kind, anchor, offset - 1);
  if (current.to <= today) return { ...previous, partial: false };
  const sameDay = addDays(previous.from, daysBetween(current.from, today));
  return { from: previous.from, to: sameDay < previous.to ? sameDay : previous.to, partial: true };
}

/** Относительное изменение; null, если сравнивать не с чем. */
export function relativeChange(current: number, previous: number): number | null {
  return previous === 0 ? null : (current - previous) / previous;
}

/** Разбивает диапазон на столбцы графика: по дням или по месяцам. Пустые столбцы сохраняются. */
export function bucketize(
  transactions: readonly Transaction[],
  range: DateRange,
  unit: 'day' | 'month',
): Bucket[] {
  const buckets: Bucket[] = [];
  const byKey = new Map<string, Bucket>();
  const keyOf = (date: IsoDate) => (unit === 'day' ? date : date.slice(0, 7));
  let cursor = unit === 'day' ? range.from : startOfMonth(range.from);
  while (cursor <= range.to) {
    const bucket: Bucket = {
      from: cursor,
      to: unit === 'day' ? cursor : endOfMonth(cursor),
      income: 0,
      expense: 0,
    };
    buckets.push(bucket);
    byKey.set(keyOf(cursor), bucket);
    cursor = unit === 'day' ? addDays(cursor, 1) : addMonths(cursor, 1);
  }
  for (const t of inRange(transactions, range)) {
    const bucket = byKey.get(keyOf(t.date));
    if (bucket) bucket[t.type] += t.amount;
  }
  return buckets;
}

/** Последние `count` месяцев, заканчивая месяцем даты `end`. */
export function monthlyTrend(
  transactions: readonly Transaction[],
  end: IsoDate,
  count: number,
): Bucket[] {
  return bucketize(transactions, { from: addMonths(end, 1 - count), to: endOfMonth(end) }, 'month');
}

export function expensesByCategory(
  transactions: readonly Transaction[],
): Record<ExpenseCategoryId, number> {
  const result = Object.fromEntries(EXPENSE_CATEGORIES.map((id) => [id, 0])) as Record<
    ExpenseCategoryId,
    number
  >;
  for (const t of transactions) {
    if (t.type === 'expense') result[t.categoryId as ExpenseCategoryId] += t.amount;
  }
  return result;
}

/** Категории с расходами, от самой затратной. */
export function categoryShares(transactions: readonly Transaction[]): CategoryShare[] {
  const amounts = expensesByCategory(transactions);
  const total = Object.values(amounts).reduce((a, b) => a + b, 0);
  return EXPENSE_CATEGORIES.filter((id) => amounts[id] > 0)
    .map((id) => ({ categoryId: id, amount: amounts[id], share: amounts[id] / total }))
    .sort((a, b) => b.amount - a.amount);
}

/**
 * Средний расход за день. Не учитываются ни будущие дни, ни дни до самой первой записи:
 * если начать вести учёт в октябре, январь–сентябрь не должны занижать среднее за год.
 */
export function averageDailyExpense(
  transactions: readonly Transaction[],
  period: DateRange,
  today: IsoDate,
): number {
  const firstRecord = transactions.reduce((min, t) => (t.date < min ? t.date : min), today);
  const from = period.from > firstRecord ? period.from : firstRecord;
  const to = period.to < today ? period.to : today;
  if (from > to) return 0;
  return sumTotals(inRange(transactions, { from, to })).expense / (daysBetween(from, to) + 1);
}
