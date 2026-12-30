import type { CategoryId, ExpenseCategoryId, IncomeCategoryId, TransactionType } from './types';

/** Порядок фиксирован: он же определяет порядок цветов на диаграммах. */
export const EXPENSE_CATEGORIES: readonly ExpenseCategoryId[] = [
  'groceries',
  'transport',
  'entertainment',
  'shopping',
  'education',
  'health',
  'home',
  'other_expense',
];

export const INCOME_CATEGORIES: readonly IncomeCategoryId[] = [
  'salary',
  'side_job',
  'transfer',
  'gift',
  'refund',
  'other_income',
];

export function categoriesFor(type: TransactionType): readonly CategoryId[] {
  return type === 'expense' ? EXPENSE_CATEGORIES : INCOME_CATEGORIES;
}

export function isExpenseCategory(id: unknown): id is ExpenseCategoryId {
  return (EXPENSE_CATEGORIES as readonly unknown[]).includes(id);
}

export function isCategoryOf(type: TransactionType, id: unknown): id is CategoryId {
  return (categoriesFor(type) as readonly unknown[]).includes(id);
}
