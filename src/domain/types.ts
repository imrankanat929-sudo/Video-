export type TransactionType = 'income' | 'expense';

export type ExpenseCategoryId =
  | 'groceries'
  | 'transport'
  | 'entertainment'
  | 'shopping'
  | 'education'
  | 'health'
  | 'home'
  | 'other_expense';

export type IncomeCategoryId = 'salary' | 'side_job' | 'transfer' | 'gift' | 'refund' | 'other_income';

export type CategoryId = ExpenseCategoryId | IncomeCategoryId;

/** Календарная дата `ГГГГ-ММ-ДД` без часового пояса: операция «за 5 марта» остаётся пятым марта где угодно. */
export type IsoDate = string;

export interface Transaction {
  id: string;
  type: TransactionType;
  /** Сумма в тиынах (1 ₸ = 100), всегда положительная. Целые числа исключают ошибки округления. */
  amount: number;
  categoryId: CategoryId;
  /** Может быть пустым — тогда интерфейс показывает название категории. */
  title: string;
  date: IsoDate;
  note: string;
  createdAt: string;
  updatedAt: string;
}

/** Поля, которые вводит пользователь. */
export type TransactionDraft = Pick<
  Transaction,
  'type' | 'amount' | 'categoryId' | 'title' | 'date' | 'note'
>;

export type BudgetId = 'total' | ExpenseCategoryId;

/** Месячный лимит. Действует каждый месяц, пока пользователь его не изменит. */
export interface Budget {
  id: BudgetId;
  limit: number;
  updatedAt: string;
}
