import { createStore } from 'zustand/vanilla';

import { createDemoData, type DemoTitle } from '@/data/demo-data';
import type { FinanceRepository } from '@/data/finance-repository';
import type { KeyValueStore } from '@/data/key-value-store';
import { createLocalFinanceRepository } from '@/data/local-finance-repository';
import { createSettingsRepository, DEFAULT_SETTINGS, type Settings } from '@/data/settings-repository';
import { budgetStatuses, newlyReachedLimits, type BudgetStatus } from '@/domain/budgets';
import { inCurrency } from '@/domain/currencies';
import { compareNewest } from '@/domain/history';
import type { Budget, BudgetId, CurrencyCode, IsoDate, Transaction, TransactionDraft } from '@/domain/types';
import { validateDraft } from '@/domain/validation';

export interface FinanceState {
  status: 'loading' | 'ready' | 'error';
  settings: Settings;
  /** Записи во всех валютах; отсортированы, сначала новые. */
  allTransactions: Transaction[];
  allBudgets: Budget[];
  /** Записи в выбранной валюте. Экраны считают итоги только по ним. */
  transactions: Transaction[];
  budgets: Budget[];
  /** Число повреждённых записей, пропущенных при загрузке. */
  skipped: number;

  init(): Promise<void>;
  /** Создаёт операцию или, если передан `id`, изменяет существующую. Возвращает вновь достигнутые лимиты. */
  saveTransaction(draft: TransactionDraft, id?: string): Promise<BudgetStatus[]>;
  deleteTransaction(id: string): Promise<void>;
  setBudget(id: BudgetId, currency: CurrencyCode, limit: number): Promise<void>;
  removeBudget(id: BudgetId, currency: CurrencyCode): Promise<void>;
  updateSettings(patch: Partial<Omit<Settings, 'demoMode'>>): Promise<void>;
  enterDemo(titles: Record<DemoTitle, string>): Promise<void>;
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

    /** Применяет изменения и заново отбирает записи выбранной валюты. */
    const update = (patch: Partial<Pick<FinanceState, 'status' | 'settings' | 'allTransactions' | 'allBudgets' | 'skipped'>>) => {
      const next = { ...get(), ...patch };
      set({
        ...patch,
        transactions: inCurrency(next.allTransactions, next.settings.currency),
        budgets: inCurrency(next.allBudgets, next.settings.currency),
      });
    };

    const statusesIn = (currency: CurrencyCode) =>
      budgetStatuses(inCurrency(get().allBudgets, currency), inCurrency(get().allTransactions, currency), today());

    const withoutBudget = (id: BudgetId, currency: CurrencyCode) =>
      get().allBudgets.filter((b) => b.id !== id || b.currency !== currency);

    const loadFrom = async (source: FinanceRepository) => {
      const { transactions, budgets, skipped } = await source.load();
      return { allTransactions: transactions.sort(compareNewest), allBudgets: budgets, skipped };
    };

    return {
      status: 'loading',
      settings: DEFAULT_SETTINGS,
      allTransactions: [],
      allBudgets: [],
      transactions: [],
      budgets: [],
      skipped: 0,

      async init() {
        set({ status: 'loading' });
        try {
          const settings = await settingsRepository.load();
          const data = await loadFrom(settings.demoMode ? demo : personal);
          update({ status: 'ready', settings, ...data });
        } catch (error) {
          console.error('Не удалось загрузить данные', error);
          set({ status: 'error' });
        }
      },

      async saveTransaction(draft, id) {
        const clean = { ...draft, title: draft.title.trim(), note: draft.note.trim() };
        const problem = validateDraft(clean, today());
        if (problem) throw new Error(`Некорректная операция: ${problem}`);

        const existing = id ? get().allTransactions.find((t) => t.id === id) : undefined;
        if (id && !existing) throw new Error('Операция не найдена');
        const stamp = now().toISOString();
        const transaction: Transaction = {
          ...clean,
          id: existing?.id ?? createId(),
          createdAt: existing?.createdAt ?? stamp,
          updatedAt: stamp,
        };
        await repository().saveTransaction(transaction);

        const before = statusesIn(transaction.currency);
        update({
          allTransactions: [...get().allTransactions.filter((t) => t.id !== transaction.id), transaction].sort(
            compareNewest,
          ),
        });
        return newlyReachedLimits(before, statusesIn(transaction.currency));
      },

      async deleteTransaction(id) {
        await repository().deleteTransaction(id);
        update({ allTransactions: get().allTransactions.filter((t) => t.id !== id) });
      },

      async setBudget(id, currency, limit) {
        const budget: Budget = { id, currency, limit, updatedAt: now().toISOString() };
        await repository().saveBudget(budget);
        update({ allBudgets: [...withoutBudget(id, currency), budget] });
      },

      async removeBudget(id, currency) {
        await repository().deleteBudget(id, currency);
        update({ allBudgets: withoutBudget(id, currency) });
      },

      async updateSettings(patch) {
        const settings = { ...get().settings, ...patch };
        await settingsRepository.save(settings);
        update({ settings });
      },

      async enterDemo(titles) {
        const data = createDemoData(today(), titles);
        await demo.replaceAll(data.transactions, data.budgets);
        const settings = { ...get().settings, demoMode: true };
        await settingsRepository.save(settings);
        update({ settings, ...(await loadFrom(demo)) });
      },

      async exitDemo() {
        const data = await loadFrom(personal);
        const settings = { ...get().settings, demoMode: false };
        await settingsRepository.save(settings);
        update({ settings, ...data });
        await demo.clear();
      },

      async eraseEverything() {
        await personal.clear();
        await demo.clear();
        // Язык остаётся: после удаления человек должен понимать, что написано на экране.
        const settings = { ...DEFAULT_SETTINGS, language: get().settings.language };
        await settingsRepository.save(settings);
        update({ settings, allTransactions: [], allBudgets: [], skipped: 0 });
      },
    };
  });
}
