import { router } from 'expo-router';
import { Pressable, StyleSheet, View } from 'react-native';

import type { BudgetStatus } from '@/domain/budgets';
import type { ExpenseCategoryId } from '@/domain/types';
import { useMoney } from '@/hooks/use-money';
import { useStrings } from '@/i18n';
import { formatPercent } from '@/i18n/format';
import { space, useColors } from '@/theme';

import { AppText } from './app-text';
import { CategoryIcon } from './category-icon';
import { TriangleAlert, Wallet } from './icons';
import { ProgressBar } from './progress-bar';

/** Предупреждение всегда несёт иконку и текст, а не только цвет. */
export function BudgetNotice({ status }: { status: BudgetStatus }) {
  const colors = useColors();
  const s = useStrings();
  if (status.level === 'ok') return null;
  const exceeded = status.level === 'exceeded';
  const color = exceeded ? colors.danger : colors.onWarningSoft;
  return (
    <View style={styles.notice}>
      <TriangleAlert size={14} color={color} />
      <AppText variant="smallStrong" color={color}>
        {exceeded ? s.budgets.exceeded : s.budgets.warning}
      </AppText>
    </View>
  );
}

export function BudgetRow({ status }: { status: BudgetStatus }) {
  const s = useStrings();
  const colors = useColors();
  const { money } = useMoney();
  const name = status.id === 'total' ? s.budgets.total : s.categories[status.id];
  const left =
    status.remaining >= 0 ? s.budgets.leftAmount(money(status.remaining)) : s.budgets.overAmount(money(-status.remaining));
  return (
    <Pressable
      accessibilityRole="button"
      onPress={() => router.push({ pathname: '/budget/[id]', params: { id: status.id } })}
      style={({ pressed }) => [styles.row, pressed && { opacity: 0.6 }]}
    >
      {status.id === 'total' ? (
        <View style={[styles.totalIcon, { backgroundColor: colors.accentSoft }]}>
          <Wallet size={20} color={colors.accentText} />
        </View>
      ) : (
        <CategoryIcon id={status.id} />
      )}
      <View style={styles.body}>
        <View style={styles.line}>
          <AppText variant="strong" numberOfLines={1} style={styles.flex}>
            {name}
          </AppText>
          <AppText variant="smallStrong" secondary>
            {formatPercent(status.ratio)}
          </AppText>
        </View>
        <ProgressBar ratio={status.ratio} level={status.level} label={name} />
        <View style={styles.line}>
          <AppText variant="small" secondary style={styles.flex}>
            {money(status.spent)} {s.budgets.of(money(status.limit))}
          </AppText>
          <AppText variant="small" secondary>
            {left}
          </AppText>
        </View>
        <BudgetNotice status={status} />
      </View>
    </Pressable>
  );
}

export function UnsetBudgetRow({ id, spent }: { id: ExpenseCategoryId; spent: number }) {
  const s = useStrings();
  const colors = useColors();
  const { money } = useMoney();
  return (
    <Pressable
      accessibilityRole="button"
      onPress={() => router.push({ pathname: '/budget/[id]', params: { id } })}
      style={({ pressed }) => [styles.row, styles.unset, pressed && { opacity: 0.6 }]}
    >
      <CategoryIcon id={id} />
      <View style={styles.flex}>
        <AppText variant="strong">{s.categories[id]}</AppText>
        <AppText variant="small" secondary>
          {s.budgets.spent} {money(spent)}
        </AppText>
      </View>
      <AppText variant="smallStrong" color={colors.accentText}>
        {s.budgets.set}
      </AppText>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  row: { flexDirection: 'row', gap: space.md, paddingVertical: space.md },
  unset: { alignItems: 'center' },
  body: { flex: 1, gap: 6 },
  line: { flexDirection: 'row', flexWrap: 'wrap', alignItems: 'center', columnGap: space.sm },
  notice: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  totalIcon: { width: 42, height: 42, borderRadius: 14, alignItems: 'center', justifyContent: 'center' },
});
