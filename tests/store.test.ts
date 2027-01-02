import { describe, expect, it, vi } from 'vitest';

import type { TransactionDraft } from '@/domain/types';
import { ru } from '@/i18n/ru';
import { createFinanceStore } from '@/state/create-finance-store';

import { memoryStore } from './helpers';

const TODAY = '2026-03-15';
const draft: TransactionDraft = {
  type: 'expense', amount: 3_500_000, currency: 'KZT', categoryId: 'groceries', title: ' Рынок ', date: TODAY, note: '',
};

function setup(kv = memoryStore()) {
  let id = 0;
  const open = async () => {
    const store = createFinanceStore({
      storage: kv.store,
      createId: () => `id-${++id}`,
      now: () => new Date(`${TODAY}T12:00:00Z`),
      today: () => TODAY,
    });
    await store.getState().init();
    return store;
  };
  return { kv, open };
}

describe('хранилище приложения', () => {
  it('операции, бюджеты и настройки переживают перезапуск', async () => {
    const { open } = setup();
    const first = await open();
    await first.getState().saveTransaction(draft);
    await first.getState().saveTransaction({ ...draft, title: 'Лишняя' });
    await first.getState().saveTransaction({ ...draft, amount: 4_000_000 }, 'id-1');
    await first.getState().deleteTransaction('id-2');
    await first.getState().setBudget('groceries', 'KZT', 6_000_000);
    await first.getState().setBudget('home', 'KZT', 1);
    await first.getState().removeBudget('home', 'KZT');
    await first.getState().updateSettings({ name: 'Асель', theme: 'dark' });

    const second = (await open()).getState();
    expect(second.transactions).toHaveLength(1);
    expect(second.transactions[0]).toMatchObject({ id: 'id-1', title: 'Рынок', amount: 4_000_000 });
    expect(second.budgets.map((b) => b.id)).toEqual(['groceries']);
    expect(second.settings).toMatchObject({ name: 'Асель', theme: 'dark' });
  });

  it('сообщает о достигнутом лимите один раз', async () => {
    const store = await setup().open();
    await store.getState().setBudget('groceries', 'KZT', 5_000_000);
    expect(await store.getState().saveTransaction(draft)).toEqual([]);
    expect((await store.getState().saveTransaction({ ...draft, amount: 700_000 })).map((s) => s.level)).toEqual(['warning']);
    expect(await store.getState().saveTransaction({ ...draft, amount: 100 })).toEqual([]);
    expect((await store.getState().saveTransaction(draft)).map((s) => s.level)).toEqual(['exceeded']);
  });

  it('при ошибке записи состояние не меняется', async () => {
    const { kv, open } = setup();
    const store = await open();
    kv.store.setItem = async () => { throw new Error('диск заполнен'); };
    await expect(store.getState().saveTransaction(draft)).rejects.toThrow('диск заполнен');
    expect(store.getState().transactions).toEqual([]);
  });

  it('отклоняет некорректную операцию', async () => {
    const store = await setup().open();
    await expect(store.getState().saveTransaction({ ...draft, amount: -1 })).rejects.toThrow();
    await expect(store.getState().saveTransaction(draft, 'нет такой')).rejects.toThrow();
  });

  it('демо не смешивается с личными данными', async () => {
    const { kv, open } = setup();
    const store = await open();
    await store.getState().saveTransaction(draft);
    await store.getState().enterDemo(ru.demoTitles);
    expect(store.getState().transactions.every((t) => t.id.startsWith('demo-'))).toBe(true);
    expect(store.getState().transactions.every((t) => t.date <= TODAY)).toBe(true);
    await store.getState().saveTransaction({ ...draft, title: 'В демо' });
    expect((await open()).getState().settings.demoMode).toBe(true);

    await store.getState().exitDemo();
    expect(store.getState().transactions.map((t) => t.title)).toEqual(['Рынок']);
    expect([...kv.data.keys()].some((k) => k.includes('/demo/'))).toBe(false);
  });

  it('пропускает повреждённые записи, не удаляя их', async () => {
    const kv = memoryStore({ 'esap/v1/personal/tx/x': '{оборвано', 'esap/v1/settings': 'не json' });
    const store = await setup(kv).open();
    expect(store.getState()).toMatchObject({ status: 'ready', transactions: [], skipped: 1 });
    expect(kv.data.has('esap/v1/personal/tx/x')).toBe(true);
  });

  it('сбой чтения даёт состояние ошибки, а не пустую историю', async () => {
    const kv = memoryStore();
    kv.store.getAllKeys = async () => { throw new Error('нет доступа'); };
    const log = vi.spyOn(console, 'error').mockImplementation(() => {});
    expect((await setup(kv).open()).getState().status).toBe('error');
    log.mockRestore();
  });

  it('полное удаление не трогает чужие ключи', async () => {
    const kv = memoryStore({ other: '1' });
    const store = await setup(kv).open();
    await store.getState().saveTransaction(draft);
    await store.getState().eraseEverything();
    expect([...kv.data.keys()].sort()).toEqual(['esap/v1/settings', 'other']);
  });

  it('валюты не складываются, у каждой свои бюджеты', async () => {
    const { open } = setup();
    const store = await open();
    await store.getState().saveTransaction(draft);
    await store.getState().setBudget('groceries', 'KZT', 6_000_000);
    await store.getState().setBudget('groceries', 'USD', 10_000);
    const reached = await store.getState().saveTransaction({ ...draft, currency: 'USD', amount: 9_000 });
    expect(reached.map((s) => [s.id, s.level])).toEqual([['groceries', 'warning']]);
    expect(store.getState().transactions.map((t) => t.currency)).toEqual(['KZT']);

    await store.getState().updateSettings({ currency: 'USD' });
    const reopened = (await open()).getState();
    expect(reopened.transactions.map((t) => t.amount)).toEqual([9_000]);
    expect(reopened.budgets.map((b) => b.limit)).toEqual([10_000]);
    await store.getState().removeBudget('groceries', 'USD');
    expect((await open()).getState().allBudgets.map((b) => b.currency)).toEqual(['KZT']);
  });

  it('записи первой версии без валюты читаются как тенге', async () => {
    const { currency: _, ...old } = { ...draft, id: 'old', title: 'Старая', createdAt: 'x', updatedAt: 'x' };
    const kv = memoryStore({
      'esap/v1/personal/tx/old': JSON.stringify(old),
      'esap/v1/personal/budget/home': JSON.stringify({ id: 'home', limit: 500, updatedAt: 'x' }),
      'esap/v1/settings': JSON.stringify({ name: 'Асель', theme: 'dark', hideAmounts: false, demoMode: false }),
    });
    const state = (await setup(kv).open()).getState();
    expect(state).toMatchObject({ skipped: 0, settings: { name: 'Асель', language: 'ru', currency: 'KZT', privacyScreen: true } });
    expect(state.transactions[0]).toMatchObject({ title: 'Старая', currency: 'KZT' });
    expect(state.budgets[0]).toMatchObject({ id: 'home', currency: 'KZT' });
  });
});
