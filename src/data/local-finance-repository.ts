import type { Budget, Transaction } from '@/domain/types';
import { isBudget, isTransaction } from '@/domain/validation';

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
  const root = `esap/v1/${workspace}/`;
  const txKey = (id: string) => `${root}tx/${id}`;
  const budgetKey = (id: string) => `${root}budget/${id}`;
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
        const value = parse(json);
        if (key.startsWith(`${root}tx/`) && isTransaction(value)) transactions.push(value);
        else if (key.startsWith(`${root}budget/`) && isBudget(value)) budgets.push(value);
        else skipped += 1;
      }
      return { transactions, budgets, skipped };
    },
    saveTransaction: (t) => store.setItem(txKey(t.id), JSON.stringify(t)),
    deleteTransaction: (id) => store.removeItem(txKey(id)),
    saveBudget: (b) => store.setItem(budgetKey(b.id), JSON.stringify(b)),
    deleteBudget: (id) => store.removeItem(budgetKey(id)),
    async replaceAll(transactions, budgets) {
      await clear();
      await store.multiSet([
        ...transactions.map((t): [string, string] => [txKey(t.id), JSON.stringify(t)]),
        ...budgets.map((b): [string, string] => [budgetKey(b.id), JSON.stringify(b)]),
      ]);
    },
    clear,
  };
}
