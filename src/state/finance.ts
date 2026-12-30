import AsyncStorage from '@react-native-async-storage/async-storage';
import { randomUUID } from 'expo-crypto';
import { useStore } from 'zustand';

import { todayIso } from '@/domain/dates';

import { createFinanceStore, type FinanceState } from './create-finance-store';

export const financeStore = createFinanceStore({
  storage: AsyncStorage,
  createId: randomUUID,
  now: () => new Date(),
  today: () => todayIso(),
});

export function useFinance<T>(selector: (state: FinanceState) => T): T {
  return useStore(financeStore, selector);
}
