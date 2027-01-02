import { CURRENCIES, CURRENCY_SYMBOLS } from '@/domain/currencies';
import { useStrings } from '@/i18n';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';

import { ChoiceDialog } from './choice-dialog';

/** Выбор валюты, в которой показаны баланс, история, аналитика и бюджеты. */
export function CurrencyDialog({ visible, onClose }: { visible: boolean; onClose: () => void }) {
  const s = useStrings();
  const currency = useFinance((state) => state.settings.currency);
  return (
    <ChoiceDialog
      visible={visible}
      title={s.currency.title}
      hint={s.currency.hint}
      value={currency}
      options={CURRENCIES.map((code) => ({
        value: code,
        label: `${s.currencies[code]} (${code})`,
        mark: CURRENCY_SYMBOLS[code],
      }))}
      onSelect={(next) =>
        void financeStore
          .getState()
          .updateSettings({ currency: next })
          .catch(() => showToast(s.common.saveFailed, 'error'))
      }
      onClose={onClose}
    />
  );
}
