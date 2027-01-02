import { DEFAULT_CURRENCY } from '@/domain/currencies';
import type { Budget, BudgetId, CurrencyCode, Transaction } from '@/domain/types';
import { isBudget, isTransaction, withDefaultCurrency } from '@/domain/validation';

import type { FinanceRepository } from './finance-repository';
import type { KeyValueStore } from './key-value-store';

/** Личные записи и демонстрационные данные лежат под разными префиксами и никогда не смешиваются. */
export type Workspace = 'personal' | 'demo';

function parse(json: string | null): unknown {
  try {
    return json === null ? null : JSON.parse(json);
  } catch {
    return null;
  }
}

/**
 * Каждая запись хранится под своим ключом, а не одним большим JSON: правка операции не
 * переписывает всю историю, сбой затрагивает одну запись, и мы не упираемся
 * в ограничение Android на размер одного значения (около 2 МБ).
 */
export function createLocalFinanceRepository(
  store: KeyValueStore,
  workspace: Workspace,
): FinanceRepository {
  // Приложение переименовано в ESEP, но ключи остались прежними: иначе старые записи «исчезли» бы.
  const root = `esap/v1/${workspace}/`;
  const txKey = (id: string) => `${root}tx/${id}`;
  // У лимитов в тенге ключ без валюты — таким он был до появления других валют.
  const budgetKey = (id: BudgetId, currency: CurrencyCode) =>
    `${root}budget/${currency === DEFAULT_CURRENCY ? id : `${currency}/${id}`}`;
  const ownKeys = async () => (await store.getAllKeys()).filter((key) => key.startsWith(root));

  const clear = async () => {
    const keys = await ownKeys();
    if (keys.length > 0) await store.multiRemove(keys);
  };

  return {
    async load() {
      const transactions: Transaction[] = [];
      const budgets: Budget[] = [];
      let skipped = 0;
      const keys = await ownKeys();
      const entries = keys.length > 0 ? await store.multiGet(keys) : [];
      for (const [key, json] of entries) {
        const value = withDefaultCurrency(parse(json));
        if (key.startsWith(`${root}tx/`) && isTransaction(value)) transactions.push(value);
        else if (key.startsWith(`${root}budget/`) && isBudget(value)) budgets.push(value);
        else skipped += 1;
      }
      return { transactions, budgets, skipped };
    },
    saveTransaction: (t) => store.setItem(txKey(t.id), JSON.stringify(t)),
    deleteTransaction: (id) => store.removeItem(txKey(id)),
    saveBudget: (b) => store.setItem(budgetKey(b.id, b.currency), JSON.stringify(b)),
    deleteBudget: (id, currency) => store.removeItem(budgetKey(id, currency)),
    async replaceAll(transactions, budgets) {
      await clear();
      await store.multiSet([
        ...transactions.map((t): [string, string] => [txKey(t.id), JSON.stringify(t)]),
        ...budgets.map((b): [string, string] => [budgetKey(b.id, b.currency), JSON.stringify(b)]),
      ]);
    },
    clear,
  };
}
