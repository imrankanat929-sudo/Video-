import { expensesByCategory, getPeriod, inRange } from './analytics';
import { EXPENSE_CATEGORIES } from './categories';
import { daysBetween } from './dates';
import type { Budget, BudgetId, IsoDate, Transaction } from './types';

/** С этой доли лимита начинаются предупреждения. */
export const WARNING_THRESHOLD = 0.8;

export type BudgetLevel = 'ok' | 'warning' | 'exceeded';

export interface BudgetStatus {
  id: BudgetId;
  limit: number;
  spent: number;
  /** Отрицательное значение — перерасход. */
  remaining: number;
  /** Доля лимита, может быть больше 1. */
  ratio: number;
  level: BudgetLevel;
}

function levelOf(spent: number, limit: number): BudgetLevel {
  if (spent > limit) return 'exceeded';
  return spent >= limit * WARNING_THRESHOLD ? 'warning' : 'ok';
}

/** Состояние бюджетов за месяц даты `date`: сначала общий, затем категории в обычном порядке. */
export function budgetStatuses(
  budgets: readonly Budget[],
  transactions: readonly Transaction[],
  date: IsoDate,
): BudgetStatus[] {
  const byCategory = expensesByCategory(inRange(transactions, getPeriod('month', date)));
  const total = Object.values(byCategory).reduce((a, b) => a + b, 0);
  const order: BudgetId[] = ['total', ...EXPENSE_CATEGORIES];
  return order.flatMap((id) => {
    const budget = budgets.find((b) => b.id === id);
    if (!budget) return [];
    const spent = id === 'total' ? total : byCategory[id];
    return {
      id,
      limit: budget.limit,
      spent,
      remaining: budget.limit - spent,
      ratio: spent / budget.limit,
      level: levelOf(spent, budget.limit),
    };
  });
}

export function budgetAlerts(statuses: readonly BudgetStatus[]): BudgetStatus[] {
  return statuses.filter((s) => s.level !== 'ok').sort((a, b) => b.ratio - a.ratio);
}

/** Бюджеты, уровень которых ухудшился после операции, — о них стоит сообщить сразу. */
export function newlyReachedLimits(
  before: readonly BudgetStatus[],
  after: readonly BudgetStatus[],
): BudgetStatus[] {
  const rank: Record<BudgetLevel, number> = { ok: 0, warning: 1, exceeded: 2 };
  return after.filter((s) => {
    const previous = before.find((b) => b.id === s.id);
    return rank[s.level] > (previous ? rank[previous.level] : 0);
  });
}

/** Сколько можно тратить в день до конца месяца, считая сегодняшний. */
export function dailyAllowance(status: BudgetStatus, today: IsoDate): number {
  const daysLeft = daysBetween(today, getPeriod('month', today).to) + 1;
  return Math.max(0, status.remaining) / daysLeft;
}
