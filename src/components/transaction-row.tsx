import { router } from 'expo-router';
import { Pressable, StyleSheet, View } from 'react-native';

import type { Transaction } from '@/domain/types';
import { useMoney } from '@/hooks/use-money';
import { useStrings } from '@/i18n';
import { formatRelativeDay, transactionTitle } from '@/i18n/format';
import { space, useColors } from '@/theme';

import { AppText } from './app-text';
import { CategoryIcon } from './category-icon';

interface TransactionRowProps {
  transaction: Transaction;
  today: string;
  /** Дата не нужна, когда строка уже стоит под заголовком дня. */
  showDate?: boolean;
}

export function TransactionRow({ transaction: t, today, showDate = true }: TransactionRowProps) {
  const colors = useColors();
  const s = useStrings();
  const { money, hidden } = useMoney();
  const income = t.type === 'income';
  const title = transactionTitle(s, t);
  const amount = money(income ? t.amount : -t.amount, { signed: true });
  const details = [
    t.title ? s.categories[t.categoryId] : income ? s.common.income : s.common.expense,
    showDate ? formatRelativeDay(s, t.date, today) : null,
  ]
    .filter(Boolean)
    .join(' · ');
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={`${title}, ${details}, ${hidden ? s.common.hiddenAmount : amount}`}
      onPress={() => router.push({ pathname: '/transaction/[id]', params: { id: t.id } })}
      style={({ pressed }) => [styles.row, pressed && { opacity: 0.6 }]}
    >
      <CategoryIcon id={t.categoryId} />
      <View style={styles.text}>
        <AppText variant="strong" numberOfLines={1}>
          {title}
        </AppText>
        <AppText variant="small" secondary numberOfLines={1}>
          {details}
        </AppText>
      </View>
      <AppText variant="strong" color={income ? colors.accentText : colors.text}>
        {amount}
      </AppText>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', alignItems: 'center', gap: space.md, paddingVertical: 10 },
  text: { flex: 1 },
});
