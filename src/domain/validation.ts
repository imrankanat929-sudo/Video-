import { isCategoryOf, isExpenseCategory } from './categories';
import { DEFAULT_CURRENCY, isCurrency } from './currencies';
import { isIsoDate } from './dates';
import { MAX_AMOUNT } from './money';
import type { Budget, IsoDate, Transaction, TransactionDraft } from './types';

export const MAX_TITLE_LENGTH = 60;
export const MAX_NOTE_LENGTH = 300;

export type DraftError = 'amount' | 'currency' | 'category' | 'date' | 'text';

const isAmount = (value: unknown): value is number =>
  typeof value === 'number' && Number.isSafeInteger(value) && value > 0 && value <= MAX_AMOUNT;

/** Правила для новой или изменённой операции. Будущие даты запрещены: баланс отражает уже случившееся. */
export function validateDraft(draft: TransactionDraft, today: IsoDate): DraftError | null {
  if (!isAmount(draft.amount)) return 'amount';
  if (!isCurrency(draft.currency)) return 'currency';
  if (!isCategoryOf(draft.type, draft.categoryId)) return 'category';
  if (!isIsoDate(draft.date) || draft.date > today) return 'date';
  if (draft.title.length > MAX_TITLE_LENGTH || draft.note.length > MAX_NOTE_LENGTH) return 'text';
  return null;
}

/** Проверка записи, прочитанной из хранилища: ей нельзя доверять вслепую. */
export function isTransaction(value: unknown): value is Transaction {
  if (typeof value !== 'object' || value === null) return false;
  const t = value as Partial<Transaction>;
  return (
    typeof t.id === 'string' &&
    (t.type === 'income' || t.type === 'expense') &&
    isAmount(t.amount) &&
    isCurrency(t.currency) &&
    isCategoryOf(t.type, t.categoryId) &&
    isIsoDate(t.date) &&
    typeof t.title === 'string' &&
    typeof t.note === 'string' &&
    typeof t.createdAt === 'string' &&
    typeof t.updatedAt === 'string'
  );
}

export function isBudget(value: unknown): value is Budget {
  if (typeof value !== 'object' || value === null) return false;
  const b = value as Partial<Budget>;
  return (
    (b.id === 'total' || isExpenseCategory(b.id)) &&
    isAmount(b.limit) &&
    isCurrency(b.currency) &&
    typeof b.updatedAt === 'string'
  );
}

/** В первой версии валюты в записях не было: всё велось в тенге. */
export function withDefaultCurrency(value: unknown): unknown {
  return typeof value === 'object' && value !== null && !('currency' in value)
    ? { ...value, currency: DEFAULT_CURRENCY }
    : value;
}
