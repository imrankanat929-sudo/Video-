import { router } from 'expo-router';
import { StyleSheet, View } from 'react-native';

import { AppText } from '@/components/app-text';
import { BudgetNotice, BudgetRow, UnsetBudgetRow } from '@/components/budget-row';
import { IconButton } from '@/components/buttons';
import { Pencil, Wallet } from '@/components/icons';
import { ProgressBar } from '@/components/progress-bar';
import { TabScreen } from '@/components/screen';
import { Card, Divider, EmptyState, SectionHeader } from '@/components/surfaces';
import { expensesByCategory, getPeriod, inRange } from '@/domain/analytics';
import { budgetStatuses, dailyAllowance, type BudgetStatus } from '@/domain/budgets';
import { EXPENSE_CATEGORIES } from '@/domain/categories';
import { MINOR_PER_UNIT } from '@/domain/money';
import { useMoney } from '@/hooks/use-money';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { monthName } from '@/i18n/format';
import { useFinance } from '@/state/finance';
import { space, useColors } from '@/theme';

const editTotal = () => router.push({ pathname: '/budget/[id]', params: { id: 'total' } });

export default function BudgetsScreen() {
  const s = useStrings();
  const colors = useColors();
  const today = useToday();
  const transactions = useFinance((state) => state.transactions);
  const budgets = useFinance((state) => state.budgets);

  const statuses = budgetStatuses(budgets, transactions, today);
  const total = statuses.find((b) => b.id === 'total');
  const spent = expensesByCategory(inRange(transactions, getPeriod('month', today)));
  const categoryLimits = statuses.filter((b) => b.id !== 'total').reduce((sum, b) => sum + b.limit, 0);
  // Сначала категории с лимитом, затем остальные; внутри групп порядок постоянный.
  const ordered = [...EXPENSE_CATEGORIES].sort(
    (a, b) => Number(statuses.some((x) => x.id === b)) - Number(statuses.some((x) => x.id === a)),
  );

  return (
    <TabScreen title={s.budgets.title}>
      <Card>
        {total ? (
          <TotalBudget status={total} today={today} />
        ) : (
          <EmptyState
            icon={Wallet}
            title={s.budgets.total}
            text={s.budgets.setTotalText}
            action={{ title: s.budgets.setTotal, onPress: editTotal }}
          />
        )}
      </Card>
      <Card>
        <SectionHeader title={s.budgets.categories} hint={s.budgets.hint} />
        {total && categoryLimits > total.limit ? (
          <AppText variant="smallStrong" color={colors.onWarningSoft}>
            {s.budgets.sumExceeds}
          </AppText>
        ) : null}
        {ordered.map((id, i) => {
          const status = statuses.find((b) => b.id === id);
          return (
            <View key={id}>
              {i > 0 ? <Divider /> : null}
              {status ? <BudgetRow status={status} /> : <UnsetBudgetRow id={id} spent={spent[id]} />}
            </View>
          );
        })}
      </Card>
    </TabScreen>
  );
}

function TotalBudget({ status, today }: { status: BudgetStatus; today: string }) {
  const s = useStrings();
  const { money, rounded } = useMoney();
  const over = status.remaining < 0;
  const title = s.budgets.totalOf(monthName(s, today));
  const allowance = dailyAllowance(status, today);
  return (
    <View style={styles.total}>
      <View style={styles.totalHeader}>
        <AppText variant="heading" style={styles.flex}>
          {title}
        </AppText>
        <IconButton icon={Pencil} label={s.common.edit} onPress={editTotal} />
      </View>
      <View>
        <AppText variant="small" secondary>
          {over ? s.budgets.over : s.budgets.left}
        </AppText>
        <AppText variant="hero" numberOfLines={1} adjustsFontSizeToFit>
          {money(Math.abs(status.remaining))}
        </AppText>
      </View>
      <ProgressBar ratio={status.ratio} level={status.level} label={title} />
      <AppText variant="small" secondary>
        {s.budgets.spent} {money(status.spent)} {s.budgets.of(money(status.limit))}
      </AppText>
      <BudgetNotice status={status} />
      {allowance >= MINOR_PER_UNIT ? <AppText variant="smallStrong">{s.budgets.perDay(rounded(allowance))}</AppText> : null}
    </View>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  total: { gap: space.sm },
  totalHeader: { flexDirection: 'row', alignItems: 'center', marginTop: -space.sm, marginRight: -space.sm },
});
