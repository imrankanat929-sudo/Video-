import { CURRENCY_SYMBOLS } from '@/domain/currencies';
import { formatCompact, formatMoney, formatMoneyRounded } from '@/domain/money';
import type { CurrencyCode } from '@/domain/types';
import { useStrings } from '@/i18n';
import { useFinance } from '@/state/finance';

const MASK = '••••••';

/**
 * Форматирование сумм с учётом настройки «Скрывать суммы». Экраны показывают деньги только через него.
 * По умолчанию — в выбранной валюте; для отдельной записи передаётся её собственная.
 */
export function useMoney(own?: CurrencyCode) {
  const hidden = useFinance((s) => s.settings.hideAmounts);
  const selected = useFinance((s) => s.settings.currency);
  const { units } = useStrings();
  const currency = own ?? selected;
  const masked = `${MASK} ${CURRENCY_SYMBOLS[currency]}`;
  return {
    hidden,
    currency,
    money: (minor: number, options?: { signed?: boolean }) =>
      hidden ? masked : formatMoney(minor, currency, options),
    rounded: (minor: number) => (hidden ? masked : formatMoneyRounded(minor, currency)),
    compact: (minor: number) => (hidden ? '•••' : formatCompact(minor, units)),
  };
}
