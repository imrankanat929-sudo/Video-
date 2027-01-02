import { useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { ScrollView, StyleSheet } from 'react-native';

import { AmountInput } from '@/components/amount-input';
import { AppText } from '@/components/app-text';
import { Button } from '@/components/buttons';
import { FieldError } from '@/components/inputs';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { expensesByCategory, getPeriod, inRange, sumTotals } from '@/domain/analytics';
import { isExpenseCategory } from '@/domain/categories';
import { amountToInput, parseAmount } from '@/domain/money';
import type { BudgetId } from '@/domain/types';
import { hapticSuccess } from '@/hooks/haptics';
import { goBack } from '@/hooks/navigation';
import { useMoney } from '@/hooks/use-money';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';
import { space } from '@/theme';

export default function BudgetFormScreen() {
  const s = useStrings();
  const today = useToday();
  const { money, currency } = useMoney();
  const params = useLocalSearchParams<{ id: string }>();
  // Неизвестный идентификатор в ссылке ведёт к общему бюджету.
  const id: BudgetId = isExpenseCategory(params.id) ? params.id : 'total';
  const transactions = useFinance((state) => state.transactions);
  const budget = useFinance((state) => state.budgets.find((b) => b.id === id));
  const [text, setText] = useState(budget ? amountToInput(budget.limit) : '');
  const [submitted, setSubmitted] = useState(false);
  const [busy, setBusy] = useState(false);
  const [failed, setFailed] = useState(false);

  const limit = parseAmount(text);
  const monthly = inRange(transactions, getPeriod('month', today));
  const spent = id === 'total' ? sumTotals(monthly).expense : expensesByCategory(monthly)[id];

  const run = async (action: () => Promise<void>, message: string) => {
    setBusy(true);
    setFailed(false);
    try {
      await action();
      hapticSuccess();
      showToast(message);
      goBack();
    } catch (error) {
      console.error(error);
      setFailed(true);
      setBusy(false);
    }
  };

  const save = () => {
    setSubmitted(true);
    if (limit !== null) void run(() => financeStore.getState().setBudget(id, currency, limit), s.budgets.saved);
  };

  return (
    <ScreenFrame>
      <ScreenHeader modal title={id === 'total' ? s.budgets.total : s.categories[id]} />
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        <AmountInput
          label={s.budgets.limitLabel}
          value={text}
          currency={currency}
          onChange={setText}
          autoFocus
          invalid={submitted && limit === null}
        />
        {submitted && limit === null ? <FieldError>{s.form.errorAmount}</FieldError> : null}
        <AppText variant="small" secondary>
          {s.budgets.spentThisMonth(money(spent))}. {s.budgets.hint}
        </AppText>
        {failed ? <FieldError>{s.common.saveFailed}</FieldError> : null}
        <Button title={s.common.save} loading={busy} onPress={save} />
        {budget ? (
          <Button
            kind="danger"
            title={s.budgets.remove}
            onPress={() => void run(() => financeStore.getState().removeBudget(id, currency), s.budgets.removed)}
          />
        ) : null}
      </ScrollView>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({ content: { padding: space.lg, gap: space.md } });
