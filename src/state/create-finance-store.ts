import { createStore } from 'zustand/vanilla';

import { createDemoData } from '@/data/demo-data';
import type { FinanceRepository } from '@/data/finance-repository';
import type { KeyValueStore } from '@/data/key-value-store';
import { createLocalFinanceRepository } from '@/data/local-finance-repository';
import { createSettingsRepository, DEFAULT_SETTINGS, type Settings } from '@/data/settings-repository';
import { budgetStatuses, newlyReachedLimits, type BudgetStatus } from '@/domain/budgets';
import { compareNewest } from '@/domain/history';
import type { Budget, BudgetId, IsoDate, Transaction, TransactionDraft } from '@/domain/types';
import { validateDraft } from '@/domain/validation';

export interface FinanceState {
  status: 'loading' | 'ready' | 'error';
  settings: Settings;
  /** Всегда отсортированы: сначала новые. */
  transactions: Transaction[];
  budgets: Budget[];
  /** Число повреждённых записей, пропущенных при загрузке. */
  skipped: number;

  init(): Promise<void>;
  /** Создаёт операцию или, если передан `id`, изменяет существующую. Возвращает вновь достигнутые лимиты. */
  saveTransaction(draft: TransactionDraft, id?: string): Promise<BudgetStatus[]>;
  deleteTransaction(id: string): Promise<void>;
  setBudget(id: BudgetId, limit: number): Promise<void>;
  removeBudget(id: BudgetId): Promise<void>;
  updateSettings(patch: Partial<Omit<Settings, 'demoMode'>>): Promise<void>;
  enterDemo(): Promise<void>;
  exitDemo(): Promise<void>;
  /** Удаляет все личные записи и настройки с устройства. */
  eraseEverything(): Promise<void>;
}

interface Dependencies {
  storage: KeyValueStore;
  createId(): string;
  now(): Date;
  today(): IsoDate;
}

/**
 * Правило для всех изменений: сначала запись в хранилище, затем обновление экрана.
 * Если запись не удалась, действие отклоняется и пользователь не видит «сохранённых» данных,
 * которых на самом деле нет.
 */
export function createFinanceStore({ storage, createId, now, today }: Dependencies) {
  const settingsRepository = createSettingsRepository(storage);
  const personal = createLocalFinanceRepository(storage, 'personal');
  const demo = createLocalFinanceRepository(storage, 'demo');

  return createStore<FinanceState>()((set, get) => {
    const repository = (): FinanceRepository => (get().settings.demoMode ? demo : personal);

    const loadFrom = async (source: FinanceRepository) => {
      const { transactions, budgets, skipped } = await source.load();
      return { transactions: transactions.sort(compareNewest), budgets, skipped };
    };

    return {
      status: 'loading',
      settings: DEFAULT_SETTINGS,
      transactions: [],
      budgets: [],
      skipped: 0,

      async init() {
        set({ status: 'loading' });
        try {
          const settings = await settingsRepository.load();
          const data = await loadFrom(settings.demoMode ? demo : personal);
          set({ status: 'ready', settings, ...data });
        } catch (error) {
          console.error('Не удалось загрузить данные', error);
          set({ status: 'error' });
        }
      },

      async saveTransaction(draft, id) {
        const clean = { ...draft, title: draft.title.trim(), note: draft.note.trim() };
        const problem = validateDraft(clean, today());
        if (problem) throw new Error(`Некорректная операция: ${problem}`);

        const existing = id ? get().transactions.find((t) => t.id === id) : undefined;
        if (id && !existing) throw new Error('Операция не найдена');
        const stamp = now().toISOString();
        const transaction: Transaction = {
          ...clean,
          id: existing?.id ?? createId(),
          createdAt: existing?.createdAt ?? stamp,
          updatedAt: stamp,
        };
        await repository().saveTransaction(transaction);

        const before = budgetStatuses(get().budgets, get().transactions, today());
        set((state) => ({
          transactions: [...state.transactions.filter((t) => t.id !== transaction.id), transaction].sort(
            compareNewest,
          ),
        }));
        return newlyReachedLimits(before, budgetStatuses(get().budgets, get().transactions, today()));
      },

      async deleteTransaction(id) {
        await repository().deleteTransaction(id);
        set((state) => ({ transactions: state.transactions.filter((t) => t.id !== id) }));
      },

      async setBudget(id, limit) {
        const budget: Budget = { id, limit, updatedAt: now().toISOString() };
        await repository().saveBudget(budget);
        set((state) => ({ budgets: [...state.budgets.filter((b) => b.id !== id), budget] }));
      },

      async removeBudget(id) {
        await repository().deleteBudget(id);
        set((state) => ({ budgets: state.budgets.filter((b) => b.id !== id) }));
      },

      async updateSettings(patch) {
        const settings = { ...get().settings, ...patch };
        await settingsRepository.save(settings);
        set({ settings });
      },

      async enterDemo() {
        const data = createDemoData(today());
        await demo.replaceAll(data.transactions, data.budgets);
        const settings = { ...get().settings, demoMode: true };
        await settingsRepository.save(settings);
        set({ settings, ...(await loadFrom(demo)) });
      },

      async exitDemo() {
        const data = await loadFrom(personal);
        const settings = { ...get().settings, demoMode: false };
        await settingsRepository.save(settings);
        set({ settings, ...data });
        await demo.clear();
      },

      async eraseEverything() {
        await personal.clear();
        await demo.clear();
        await settingsRepository.save(DEFAULT_SETTINGS);
        set({ settings: DEFAULT_SETTINGS, transactions: [], budgets: [], skipped: 0 });
      },
    };
  });
}
