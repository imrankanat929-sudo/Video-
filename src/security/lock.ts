import AsyncStorage from '@react-native-async-storage/async-storage';
import { CryptoDigestAlgorithm, digestStringAsync, randomUUID } from 'expo-crypto';
import { useStore } from 'zustand';

import { createLockStore, type LockState } from './create-lock-store';
import { secretStore } from './secret-store';

export const lockStore = createLockStore({
  secrets: secretStore,
  storage: AsyncStorage,
  digest: (text) => digestStringAsync(CryptoDigestAlgorithm.SHA256, text),
  createSalt: randomUUID,
  now: () => Date.now(),
});

export function useLock<T>(selector: (state: LockState) => T): T {
  return useStore(lockStore, selector);
}
