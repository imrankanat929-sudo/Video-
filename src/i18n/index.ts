import { ru, type Dictionary } from './ru';

export type { Dictionary };

/**
 * Пока доступен один язык. Чтобы добавить другой, создайте словарь типа `Dictionary`
 * и выбирайте его здесь по настройке пользователя: экраны получают тексты только через этот хук.
 */
export function useStrings(): Dictionary {
  return ru;
}
