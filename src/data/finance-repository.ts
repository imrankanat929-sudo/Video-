import type { Budget, BudgetId, CurrencyCode, Transaction } from '@/domain/types';

export interface FinanceSnapshot {
  transactions: Transaction[];
  budgets: Budget[];
  /** Сколько записей не удалось прочитать. Они остаются в хранилище нетронутыми. */
  skipped: number;
}

/**
 * Единственная точка доступа к финансовым записям. Экраны и состояние не знают, где лежат данные,
 * поэтому реализация с синхронизацией подключится без изменений интерфейса приложения.
 */
export interface FinanceRepository {
  load(): Promise<FinanceSnapshot>;
  saveTransaction(transaction: Transaction): Promise<void>;
  deleteTransaction(id: string): Promise<void>;
  saveBudget(budget: Budget): Promise<void>;
  deleteBudget(id: BudgetId, currency: CurrencyCode): Promise<void>;
  /** Полностью заменяет содержимое пространства. */
  replaceAll(transactions: Transaction[], budgets: Budget[]): Promise<void>;
  clear(): Promise<void>;
}
