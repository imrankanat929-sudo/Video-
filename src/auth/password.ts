export const MIN_PASSWORD_LENGTH = 10;
/** Очень длинный пароль заставил бы сервер долго считать хеш. */
export const MAX_PASSWORD_LENGTH = 128;

const COMMON = ['password', 'qwerty', 'йцукен', 'пароль', '123456', '12345', 'iloveyou', 'admin', 'esep'];

/** Правила одни и те же в приложении и на сервере; решает всегда сервер. */
export function isStrongPassword(password: string, contact = ''): boolean {
  if (password.length < MIN_PASSWORD_LENGTH || password.length > MAX_PASSWORD_LENGTH) return false;
  if (new Set(password).size < 5 || /^\d+$/.test(password)) return false;
  const lower = password.toLowerCase();
  const name = contact.toLowerCase().split('@')[0] ?? '';
  if (name.length >= 4 && lower.includes(name)) return false;
  // «qwerty123456» состоит только из расхожих кусков: после их удаления почти ничего не остаётся.
  const rest = COMMON.reduce((text, word) => text.replaceAll(word, ''), lower);
  return rest.length >= 4;
}
