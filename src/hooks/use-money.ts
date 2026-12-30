import { formatCompact, formatMoney, formatMoneyRounded } from '@/domain/money';
import { useStrings } from '@/i18n';
import { useFinance } from '@/state/finance';

const MASK = '••••••';

/** Форматирование сумм с учётом настройки «Скрывать суммы». Экраны показывают деньги только через него. */
export function useMoney() {
  const hidden = useFinance((s) => s.settings.hideAmounts);
  const { units } = useStrings();
  return {
    hidden,
    money: (minor: number, options?: { signed?: boolean }) =>
      hidden ? `${MASK} ₸` : formatMoney(minor, options),
    rounded: (minor: number) => (hidden ? `${MASK} ₸` : formatMoneyRounded(minor)),
    compact: (minor: number) => (hidden ? '•••' : formatCompact(minor, units)),
  };
}
