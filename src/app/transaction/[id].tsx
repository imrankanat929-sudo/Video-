import { router, useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { ScrollView, StyleSheet, View } from 'react-native';

import { AppText } from '@/components/app-text';
import { Button } from '@/components/buttons';
import { CategoryIcon } from '@/components/category-icon';
import { ConfirmDialog } from '@/components/dialogs';
import { Pencil, ReceiptText, Trash } from '@/components/icons';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { Card, Divider, EmptyState } from '@/components/surfaces';
import { goBack } from '@/hooks/navigation';
import { useMoney } from '@/hooks/use-money';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { formatDayWithWeekday, transactionTitle } from '@/i18n/format';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';
import { space, useColors } from '@/theme';

export default function TransactionDetailsScreen() {
  const s = useStrings();
  const colors = useColors();
  const today = useToday();
  const { id } = useLocalSearchParams<{ id: string }>();
  const t = useFinance((state) => state.allTransactions.find((item) => item.id === id));
  const { money } = useMoney(t?.currency);
  const [confirming, setConfirming] = useState(false);

  if (!t) {
    return (
      <ScreenFrame>
        <ScreenHeader title={s.details.title} />
        <EmptyState icon={ReceiptText} title={s.details.notFound} text={s.details.notFoundText} />
      </ScreenFrame>
    );
  }

  const income = t.type === 'income';
  const remove = async () => {
    try {
      await financeStore.getState().deleteTransaction(t.id);
      setConfirming(false);
      showToast(s.details.deleted);
      goBack();
    } catch {
      setConfirming(false);
      showToast(s.common.deleteFailed, 'error');
    }
  };

  const rows = [
    [s.details.type, income ? s.common.income : s.common.expense],
    [s.details.category, s.categories[t.categoryId]],
    [s.details.date, formatDayWithWeekday(s, t.date, today)],
  ] as const;

  return (
    <ScreenFrame>
      <ScreenHeader title={s.details.title} />
      <ScrollView contentContainerStyle={styles.content}>
        <View style={styles.hero}>
          <CategoryIcon id={t.categoryId} size={64} />
          <AppText variant="heading" center>
            {transactionTitle(s, t)}
          </AppText>
          <AppText variant="hero" center color={income ? colors.accentText : colors.text} numberOfLines={1} adjustsFontSizeToFit>
            {money(income ? t.amount : -t.amount, { signed: true })}
          </AppText>
        </View>
        <Card style={styles.card}>
          {rows.map(([label, value], i) => (
            <View key={label}>
              {i > 0 ? <Divider /> : null}
              <View style={styles.row}>
                <AppText secondary>{label}</AppText>
                <AppText variant="strong" style={styles.value}>
                  {value}
                </AppText>
              </View>
            </View>
          ))}
          {t.note ? (
            <>
              <Divider />
              <View style={styles.note}>
                <AppText secondary>{s.details.note}</AppText>
                <AppText selectable>{t.note}</AppText>
              </View>
            </>
          ) : null}
        </Card>
        <Button
          icon={Pencil}
          title={s.common.edit}
          onPress={() => router.push({ pathname: '/transaction/form', params: { id: t.id } })}
        />
        <Button icon={Trash} kind="danger" title={s.common.delete} onPress={() => setConfirming(true)} />
      </ScrollView>
      <ConfirmDialog
        visible={confirming}
        title={s.details.deleteTitle}
        text={s.details.deleteText}
        confirmTitle={s.common.delete}
        onConfirm={remove}
        onClose={() => setConfirming(false)}
      />
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  content: { padding: space.lg, gap: space.md },
  hero: { alignItems: 'center', gap: space.sm, paddingVertical: space.lg },
  card: { paddingVertical: space.xs, marginBottom: space.sm },
  row: { flexDirection: 'row', justifyContent: 'space-between', gap: space.lg, paddingVertical: space.md },
  value: { flexShrink: 1, textAlign: 'right' },
  note: { gap: space.xs, paddingVertical: space.md },
});
