export type ContactKind = 'phone' | 'email';

export interface Contact {
  kind: ContactKind;
  value: string;
}

/**
 * Приводит номер к виду +77011234567. Местные записи «8 701…» и «701…» считаются казахстанскими,
 * для остальных стран нужен полный номер с «+».
 */
export function normalizePhone(input: string): string | null {
  const plus = input.trim().startsWith('+');
  const digits = input.replace(/\D/g, '');
  if (/[^\d\s()+-]/.test(input)) return null;
  if (!plus) {
    if (/^8\d{10}$/.test(digits)) return `+7${digits.slice(1)}`;
    if (/^7\d{9}$/.test(digits)) return `+7${digits}`;
    if (/^7\d{10}$/.test(digits)) return `+${digits}`;
    return null;
  }
  if (digits.startsWith('7')) return digits.length === 11 ? `+${digits}` : null;
  return /^[1-9]\d{7,14}$/.test(digits) ? `+${digits}` : null;
}

export function normalizeEmail(input: string): string | null {
  const email = input.trim().toLowerCase();
  return email.length <= 254 && /^[^\s@]+@[^\s@.]+(\.[^\s@.]+)+$/.test(email) ? email : null;
}

export function normalizeContact(kind: ContactKind, input: string): Contact | null {
  const value = kind === 'phone' ? normalizePhone(input) : normalizeEmail(input);
  return value === null ? null : { kind, value };
}
