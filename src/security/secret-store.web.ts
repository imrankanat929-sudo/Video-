import AsyncStorage from '@react-native-async-storage/async-storage';

import type { SecretStore } from './secret-store';

/** В браузере нет защищённого хранилища. Об этом сказано на экране «Безопасность». */
export const secretStore: SecretStore = {
  getItem: (key) => AsyncStorage.getItem(key),
  setItem: (key, value) => AsyncStorage.setItem(key, value),
  removeItem: (key) => AsyncStorage.removeItem(key),
};
