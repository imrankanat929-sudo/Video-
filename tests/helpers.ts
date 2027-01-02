import type { KeyValueStore } from '@/data/key-value-store';
import type { Transaction } from '@/domain/types';

export function memoryStore(initial: Record<string, string> = {}) {
  const data = new Map(Object.entries(initial));
  const store: KeyValueStore = {
    getItem: async (k) => data.get(k) ?? null,
    setItem: async (k, v) => void data.set(k, v),
    removeItem: async (k) => void data.delete(k),
    getAllKeys: async () => [...data.keys()],
    multiGet: async (keys) => keys.map((k) => [k, data.get(k) ?? null] as const),
    multiSet: async (entries) => entries.forEach(([k, v]) => data.set(k, v)),
    multiRemove: async (keys) => keys.forEach((k) => data.delete(k)),
  };
  return { data, store };
}

let counter = 0;
export function tx(patch: Partial<Transaction>): Transaction {
  counter += 1;
  return {
    id: `t${counter}`,
    type: 'expense',
    amount: 100_000,
    currency: 'KZT',
    categoryId: 'groceries',
    title: '',
    date: '2026-03-10',
    note: '',
    createdAt: `2026-03-10T10:00:${String(counter % 60).padStart(2, '0')}.000Z`,
    updatedAt: '2026-03-10T10:00:00.000Z',
    ...patch,
  };
}
