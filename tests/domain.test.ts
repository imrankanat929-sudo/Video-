import { describe, expect, it } from 'vitest';

import {
  averageDailyExpense,
  bucketize,
  calculateBalance,
  categoryShares,
  getComparisonRange,
  getPeriod,
  monthlyTrend,
  relativeChange,
} from '@/domain/analytics';
import { budgetAlerts, budgetStatuses, dailyAllowance } from '@/domain/budgets';
import { addDays, addMonths, endOfMonth, isIsoDate, monthGrid, startOfWeek, todayIso } from '@/domain/dates';
import { buildHistoryRows, EMPTY_FILTER, filterTransactions } from '@/domain/history';
import { amountToInput, formatAmountInput, formatCompact, formatMoney, MAX_AMOUNT, parseAmount } from '@/domain/money';
import { isTransaction, validateDraft } from '@/domain/validation';

import { tx } from './helpers';

const plain = (s: string) => s.replace(/\u00A0/g, ' ');

describe('деньги', () => {
  it('разбирает ввод', () => {
    expect(parseAmount('12 500')).toBe(1_250_000);
    expect(parseAmount('99,9')).toBe(9_990);
    expect(parseAmount('0,01')).toBe(1);
    expect(parseAmount('1.15')).toBe(115);
    expect(parseAmount('5,')).toBe(500);
    for (const bad of ['', '0', '0,00', '-5', 'abc', '1,234', '1,2,3', '9999999999']) expect(parseAmount(bad)).toBeNull();
  });
  it('форматирует ввод по мере набора и обратно', () => {
    expect(plain(formatAmountInput('1234567'))).toBe('1 234 567');
    expect(formatAmountInput('007')).toBe('7');
    expect(formatAmountInput(',5')).toBe('0,5');
    expect(formatAmountInput('12.345')).toBe('12,34');
    for (const n of [1, 100, 1_250_050, MAX_AMOUNT]) expect(parseAmount(amountToInput(n))).toBe(n);
  });
  it('показывает суммы', () => {
    expect(plain(formatMoney(6_000_000, 'KZT'))).toBe('60 000 ₸');
    expect(plain(formatMoney(-150_050, 'KZT'))).toBe('−1 500,50 ₸');
    expect(plain(formatMoney(100, 'KZT', { signed: true }))).toBe('+1 ₸');
    expect(plain(formatMoney(1_250, 'USD'))).toBe('12,50 $');
    expect(parseAmount('1 000 ₽')).toBe(100_000);
    const units = { thousand: 'тыс', million: 'млн' };
    expect(plain(formatCompact(950_000, units))).toBe('9 500');
    expect(plain(formatCompact(1_250_000, units))).toBe('12,5 тыс');
    expect(plain(formatCompact(99_995_000, units))).toBe('1 млн');
  });
});

describe('даты', () => {
  it('считает календарь', () => {
    expect(addDays('2028-02-28', 1)).toBe('2028-02-29');
    expect(addMonths('2026-01-31', 1)).toBe('2026-02-01');
    expect(addMonths('2026-01-15', -1)).toBe('2025-12-01');
    expect(endOfMonth('2026-02-10')).toBe('2026-02-28');
    expect(startOfWeek('2026-03-01')).toBe('2026-02-23'); // воскресенье
    expect(isIsoDate('2026-02-30')).toBe(false);
    expect(todayIso(new Date(2026, 0, 5, 23, 59))).toBe('2026-01-05');
  });
  it('строит сетку месяца с понедельника', () => {
    const grid = monthGrid('2026-03-15');
    expect(grid.every((w) => w.length === 7)).toBe(true);
    expect(grid[0]).toEqual([null, null, null, null, null, null, '2026-03-01']);
    expect(grid.flat().filter(Boolean)).toHaveLength(31);
  });
});

describe('аналитика', () => {
  const list = [
    tx({ type: 'income', categoryId: 'salary', amount: 50_000_000, date: '2026-03-05' }),
    tx({ amount: 3_000_000, date: '2026-03-01' }),
    tx({ amount: 1_000_000, date: '2026-03-10', categoryId: 'transport' }),
    tx({ amount: 2_000_000, date: '2026-02-05' }),
    tx({ amount: 9_000_000, date: '2026-02-20' }),
  ];
  it('баланс', () => {
    expect(calculateBalance([])).toBe(0);
    expect(calculateBalance(list)).toBe(35_000_000);
  });
  it('периоды', () => {
    expect(getPeriod('week', '2026-03-11')).toEqual({ from: '2026-03-09', to: '2026-03-15' });
    expect(getPeriod('month', '2026-03-31', -1)).toEqual({ from: '2026-02-01', to: '2026-02-28' });
    expect(getPeriod('year', '2026-03-11', -1)).toEqual({ from: '2025-01-01', to: '2025-12-31' });
  });
  it('текущий период сравнивается с той же частью прошлого', () => {
    expect(getComparisonRange('month', '2026-03-10', 0, '2026-03-10')).toEqual({ from: '2026-02-01', to: '2026-02-10', partial: true });
    expect(getComparisonRange('month', '2026-03-30', 0, '2026-03-30')).toEqual({ from: '2026-02-01', to: '2026-02-28', partial: true });
    expect(getComparisonRange('month', '2026-03-10', -1, '2026-03-10')).toEqual({ from: '2026-01-01', to: '2026-01-31', partial: false });
    expect(relativeChange(5, 0)).toBeNull();
    expect(relativeChange(150, 100)).toBe(0.5);
  });
  it('столбцы сохраняют пустые дни и сходятся с итогом', () => {
    const days = bucketize(list, getPeriod('month', '2026-03-10'), 'day');
    expect(days).toHaveLength(31);
    expect(days.reduce((a, b) => a + b.expense, 0)).toBe(4_000_000);
    const trend = monthlyTrend(list, '2026-03-10', 6);
    expect(trend.map((b) => b.from.slice(0, 7))).toEqual(['2025-10', '2025-11', '2025-12', '2026-01', '2026-02', '2026-03']);
    expect(trend[4]?.expense).toBe(11_000_000);
  });
  it('категории и среднее', () => {
    const march = list.filter((t) => t.date >= '2026-03-01');
    expect(categoryShares(march).map((s) => [s.categoryId, s.share])).toEqual([['groceries', 0.75], ['transport', 0.25]]);
    expect(averageDailyExpense(list, getPeriod('month', '2026-03-10'), '2026-03-10')).toBe(400_000);
    expect(averageDailyExpense(list, getPeriod('month', '2026-02-10'), '2026-03-10')).toBeCloseTo(11_000_000 / 24); // учёт начат 5 февраля
    expect(averageDailyExpense(list, getPeriod('year', '2026-03-10'), '2026-03-10')).toBeCloseTo(15_000_000 / 34);
    expect(averageDailyExpense(list, getPeriod('year', '2025-03-10'), '2026-03-10')).toBe(0);
  });
});

describe('бюджеты', () => {
  const budget = (id: 'total' | 'groceries' | 'transport', limit: number) => ({ id, currency: 'KZT' as const, limit, updatedAt: '' });
  it('пример из ТЗ: 60 000 − 35 000 = 25 000', () => {
    const [s] = budgetStatuses([budget('groceries', 6_000_000)], [tx({ amount: 3_500_000 }), tx({ amount: 900_000, date: '2026-02-28' })], '2026-03-15');
    expect(s).toMatchObject({ spent: 3_500_000, remaining: 2_500_000, level: 'ok' });
  });
  it('уровни и предупреждения', () => {
    const list = [tx({ amount: 80 }), tx({ amount: 101, categoryId: 'transport' })];
    const statuses = budgetStatuses([budget('transport', 100), budget('groceries', 100), budget('total', 1000)], list, '2026-03-15');
    expect(statuses.map((s) => [s.id, s.level])).toEqual([['total', 'ok'], ['groceries', 'warning'], ['transport', 'exceeded']]);
    expect(budgetAlerts(statuses).map((s) => s.id)).toEqual(['transport', 'groceries']);
    expect(dailyAllowance(statuses[0]!, '2026-03-31')).toBe(819);
    expect(dailyAllowance(statuses[2]!, '2026-03-31')).toBe(0);
  });
});

describe('история', () => {
  const list = [
    tx({ id: 'a', title: 'Ёлка', date: '2026-02-20', amount: 5 }),
    tx({ id: 'b', title: '', date: '2026-03-01', amount: 9, categoryId: 'transport' }),
    tx({ id: 'c', type: 'income', categoryId: 'salary', title: 'Аванс', date: '2026-03-01', amount: 7 }),
  ];
  const titleOf = (t: { title: string }) => t.title || 'Транспорт';
  const ids = (patch: object) => filterTransactions(list, { ...EMPTY_FILTER, ...patch }, titleOf).map((t) => t.id);
  it('фильтрует, ищет и сортирует', () => {
    expect(ids({})).toEqual(['c', 'b', 'a']);
    expect(ids({ query: ' елка ' })).toEqual(['a']);
    expect(ids({ query: 'трансп' })).toEqual(['b']);
    expect(ids({ type: 'income' })).toEqual(['c']);
    expect(ids({ categories: ['groceries', 'transport'] })).toEqual(['b', 'a']);
    expect(ids({ range: { from: '2026-03-01', to: '2026-03-01' } })).toEqual(['c', 'b']);
    expect(ids({ sort: 'largest' })).toEqual(['b', 'c', 'a']);
    expect(ids({ sort: 'oldest' })).toEqual(['a', 'b', 'c']);
  });
  it('группирует по месяцам и дням', () => {
    const rows = buildHistoryRows(filterTransactions(list, EMPTY_FILTER, titleOf), 'newest');
    expect(rows.map((r) => r.kind)).toEqual(['month', 'day', 'transaction', 'transaction', 'month', 'day', 'transaction']);
    expect(rows[0]).toMatchObject({ income: 7, expense: 9 });
    expect(buildHistoryRows(list, 'largest').every((r) => r.kind === 'transaction')).toBe(true);
  });
});

describe('проверка данных', () => {
  const draft = { type: 'expense', amount: 100, currency: 'KZT', categoryId: 'home', title: '', date: '2026-03-10', note: '' } as const;
  it('черновик', () => {
    expect(validateDraft(draft, '2026-03-10')).toBeNull();
    expect(validateDraft({ ...draft, amount: 0 }, '2026-03-10')).toBe('amount');
    expect(validateDraft({ ...draft, categoryId: 'salary' }, '2026-03-10')).toBe('category');
    expect(validateDraft({ ...draft, date: '2026-03-11' }, '2026-03-10')).toBe('date');
  });
  it('запись из хранилища', () => {
    expect(isTransaction(tx({}))).toBe(true);
    expect(isTransaction({ ...tx({}), amount: 1.5 })).toBe(false);
    expect(isTransaction(null)).toBe(false);
  });
});
