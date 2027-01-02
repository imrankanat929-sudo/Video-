import { useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { KeyboardAvoidingView, Platform, Pressable, ScrollView, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { AmountInput } from '@/components/amount-input';
import { AppText } from '@/components/app-text';
import { Button } from '@/components/buttons';
import { CategoryIcon } from '@/components/category-icon';
import { DateDialog } from '@/components/dialogs';
import { ReceiptText } from '@/components/icons';
import { Chip, Field, FieldError, Segmented } from '@/components/inputs';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { EmptyState } from '@/components/surfaces';
import { categoriesFor } from '@/domain/categories';
import { CURRENCIES, CURRENCY_SYMBOLS } from '@/domain/currencies';
import { addDays } from '@/domain/dates';
import { amountToInput, parseAmount } from '@/domain/money';
import type { CategoryId, CurrencyCode, Transaction, TransactionType } from '@/domain/types';
import { MAX_NOTE_LENGTH, MAX_TITLE_LENGTH } from '@/domain/validation';
import { hapticSuccess } from '@/hooks/haptics';
import { goBack } from '@/hooks/navigation';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { formatDay, formatPercent } from '@/i18n/format';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';
import { radius, space, useColors } from '@/theme';

export default function TransactionFormScreen() {
  const s = useStrings();
  const { id } = useLocalSearchParams<{ id?: string }>();
  const existing = useFinance((state) => (id ? state.allTransactions.find((t) => t.id === id) : undefined));
  return (
    <ScreenFrame>
      <ScreenHeader modal title={id ? s.form.editTitle : s.form.newTitle} />
      {id && !existing ? (
        <EmptyState icon={ReceiptText} title={s.details.notFound} text={s.details.notFoundText} />
      ) : (
        <TransactionForm key={id ?? 'new'} existing={existing} />
      )}
    </ScreenFrame>
  );
}

function TransactionForm({ existing }: { existing: Transaction | undefined }) {
  const colors = useColors();
  const s = useStrings();
  const today = useToday();
  const insets = useSafeAreaInsets();

  const [type, setType] = useState<TransactionType>(existing?.type ?? 'expense');
  const selectedCurrency = useFinance((state) => state.settings.currency);
  const [currency, setCurrency] = useState<CurrencyCode>(existing?.currency ?? selectedCurrency);
  const [amountText, setAmountText] = useState(existing ? amountToInput(existing.amount) : '');
  const [categoryId, setCategoryId] = useState<CategoryId | null>(existing?.categoryId ?? null);
  const [title, setTitle] = useState(existing?.title ?? '');
  const [date, setDate] = useState(existing?.date ?? today);
  const [note, setNote] = useState(existing?.note ?? '');
  const [calendarOpen, setCalendarOpen] = useState(false);
  const [submitted, setSubmitted] = useState(false);
  const [saving, setSaving] = useState(false);
  const [saveFailed, setSaveFailed] = useState(false);

  const amount = parseAmount(amountText);
  const yesterday = addDays(today, -1);
  const otherDate = date !== today && date !== yesterday;

  const changeType = (next: TransactionType) => {
    setType(next);
    // Категории доходов и расходов не пересекаются.
    if (next !== type) setCategoryId(null);
  };

  const save = async () => {
    setSubmitted(true);
    if (amount === null || categoryId === null) return;
    setSaving(true);
    setSaveFailed(false);
    try {
      const reached = await financeStore
        .getState()
        .saveTransaction({ type, amount, currency, categoryId, title, date, note }, existing?.id);
      if (currency !== selectedCurrency) {
        // Показываем экран в валюте новой записи, иначе она «исчезла» бы. Сама запись уже сохранена.
        await financeStore.getState().updateSettings({ currency }).catch(console.warn);
      }
      hapticSuccess();
      const worst = [...reached].sort((a, b) => b.ratio - a.ratio)[0];
      if (worst) {
        const name = worst.id === 'total' ? s.budgets.total : s.categories[worst.id];
        showToast(s.budgets.reached(name, formatPercent(worst.ratio)), 'warning');
      } else {
        showToast(existing ? s.form.savedChanges : type === 'income' ? s.form.savedIncome : s.form.savedExpense);
      }
      goBack();
    } catch (error) {
      console.error(error);
      setSaveFailed(true);
      setSaving(false);
    }
  };

  return (
    <KeyboardAvoidingView style={styles.flex} behavior={Platform.OS === 'ios' ? 'padding' : 'height'}>
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        <Segmented
          value={type}
          onChange={changeType}
          options={[
            { value: 'expense', label: s.common.expense },
            { value: 'income', label: s.common.income },
          ]}
        />

        <View style={styles.group}>
          <AmountInput
            label={s.form.amount}
            value={amountText}
            currency={currency}
            onChange={setAmountText}
            autoFocus={!existing}
            invalid={submitted && amount === null}
          />
          <Segmented
            value={currency}
            onChange={setCurrency}
            options={CURRENCIES.map((code) => ({
              value: code,
              label: CURRENCY_SYMBOLS[code],
              accessibilityLabel: s.currencies[code],
            }))}
          />
          {submitted && amount === null ? <FieldError>{s.form.errorAmount}</FieldError> : null}
        </View>

        <View style={styles.group}>
          <AppText variant="smallStrong" secondary>
            {s.form.category}
          </AppText>
          <View style={styles.categories}>
            {categoriesFor(type).map((id) => {
              const selected = id === categoryId;
              return (
                <Pressable
                  key={id}
                  accessibilityRole="button"
                  accessibilityState={{ selected }}
                  onPress={() => setCategoryId(id)}
                  style={[
                    styles.category,
                    {
                      backgroundColor: selected ? colors.accentSoft : 'transparent',
                      borderColor: selected ? colors.accent : 'transparent',
                    },
                  ]}
                >
                  <CategoryIcon id={id} size={44} />
                  <AppText
                    variant="tiny"
                    color={selected ? colors.accentText : colors.text}
                    numberOfLines={1}
                    maxFontSizeMultiplier={1.1}
                  >
                    {s.categories[id]}
                  </AppText>
                </Pressable>
              );
            })}
          </View>
          {submitted && categoryId === null ? <FieldError>{s.form.errorCategory}</FieldError> : null}
        </View>

        <Field
          label={s.form.title}
          placeholder={s.form.titlePlaceholder}
          value={title}
          onChangeText={setTitle}
          maxLength={MAX_TITLE_LENGTH}
        />

        <View style={styles.group}>
          <AppText variant="smallStrong" secondary>
            {s.form.date}
          </AppText>
          <View style={styles.chips}>
            <Chip label={s.common.today} selected={date === today} onPress={() => setDate(today)} />
            <Chip label={s.common.yesterday} selected={date === yesterday} onPress={() => setDate(yesterday)} />
            <Chip
              label={otherDate ? formatDay(s, date, today) : s.form.pickDate}
              selected={otherDate}
              onPress={() => setCalendarOpen(true)}
            />
          </View>
        </View>

        <Field
          label={s.form.note}
          placeholder={s.form.notePlaceholder}
          value={note}
          onChangeText={setNote}
          maxLength={MAX_NOTE_LENGTH}
          multiline
        />
      </ScrollView>

      <View style={[styles.footer, { borderColor: colors.border, paddingBottom: Math.max(insets.bottom, space.lg) }]}>
        {saveFailed ? <FieldError>{s.common.saveFailed}</FieldError> : null}
        <Button
          title={existing ? s.form.saveChanges : type === 'income' ? s.form.addIncome : s.form.addExpense}
          loading={saving}
          onPress={save}
        />
      </View>

      <DateDialog
        visible={calendarOpen}
        value={date}
        max={today}
        onSelect={setDate}
        onClose={() => setCalendarOpen(false)}
      />
    </KeyboardAvoidingView>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  content: { padding: space.lg, gap: space.xl },
  group: { gap: space.sm },
  categories: { flexDirection: 'row', flexWrap: 'wrap', rowGap: space.xs },
  category: {
    width: '25%',
    alignItems: 'center',
    gap: 6,
    paddingVertical: space.sm,
    borderWidth: 1.5,
    borderRadius: radius.md,
  },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: space.sm },
  footer: { paddingHorizontal: space.lg, paddingTop: space.md, gap: space.sm, borderTopWidth: StyleSheet.hairlineWidth },
});
