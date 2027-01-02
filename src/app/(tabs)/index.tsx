import { router } from 'expo-router';
import { Pressable, StyleSheet, View } from 'react-native';

import { AppText } from '@/components/app-text';
import { Avatar } from '@/components/avatar';
import { BalanceCard } from '@/components/balance-card';
import { IconButton } from '@/components/buttons';
import { CategoryGrid } from '@/components/category-grid';
import { Bell, Wallet } from '@/components/icons';
import { Logo } from '@/components/logo';
import { TabScreen } from '@/components/screen';
import { SpendingCard } from '@/components/spending-card';
import { Card, Divider, EmptyState, SectionHeader } from '@/components/surfaces';
import { TransactionRow } from '@/components/transaction-row';
import { calculateBalance, expensesByCategory, getPeriod, inRange, sumTotals } from '@/domain/analytics';
import { budgetAlerts, budgetStatuses } from '@/domain/budgets';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { formatMonth, monthName } from '@/i18n/format';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';
import { space } from '@/theme';

const RECENT_COUNT = 5;

export default function HomeScreen() {
  const s = useStrings();
  const today = useToday();
  const transactions = useFinance((state) => state.transactions);
  const budgets = useFinance((state) => state.budgets);
  const settings = useFinance((state) => state.settings);

  const month = getPeriod('month', today);
  const monthly = inRange(transactions, month);
  const totals = sumTotals(monthly);
  const alerts = budgetAlerts(budgetStatuses(budgets, transactions, today));
  const recent = transactions.slice(0, RECENT_COUNT);

  const enterDemo = () =>
    financeStore
      .getState()
      .enterDemo(s.demoTitles)
      .catch(() => showToast(s.common.saveFailed, 'error'));

  return (
    <TabScreen>
      <View style={styles.header}>
        <Logo />
        <View style={styles.headerActions}>
          <IconButton
            icon={Bell}
            label={alerts.length > 0 ? s.home.alertsWithCount(alerts.length) : s.home.alerts}
            badge={alerts.length > 0}
            onPress={() => router.push('/alerts')}
          />
          <Pressable
            accessibilityRole="button"
            accessibilityLabel={s.home.openProfile}
            hitSlop={4}
            onPress={() => router.navigate('/profile')}
          >
            <Avatar name={settings.name} />
          </Pressable>
        </View>
      </View>
      <AppText variant="title" accessibilityRole="header">
        {s.home.greeting(new Date().getHours(), settings.name)}
      </AppText>

      <BalanceCard
        balance={calculateBalance(transactions)}
        income={totals.income}
        expense={totals.expense}
        month={monthName(s, today)}
      />

      {transactions.length === 0 ? (
        <Card>
          <EmptyState
            icon={Wallet}
            title={s.home.emptyTitle}
            text={s.home.emptyText}
            action={{ title: s.home.emptyAction, onPress: () => router.push('/transaction/form') }}
            secondaryAction={settings.demoMode ? undefined : { title: s.home.emptyDemo, onPress: enterDemo }}
          />
        </Card>
      ) : (
        <>
          <SpendingCard transactions={transactions} today={today} />
          <Card>
            <SectionHeader title={s.home.categories} hint={formatMonth(s, today)} />
            <CategoryGrid amounts={expensesByCategory(monthly)} range={month} />
          </Card>
          <Card>
            <SectionHeader
              title={s.home.recent}
              action={{ title: s.home.seeAll, onPress: () => router.push('/history') }}
            />
            {recent.map((t, i) => (
              <View key={t.id}>
                {i > 0 ? <Divider /> : null}
                <TransactionRow transaction={t} today={today} />
              </View>
            ))}
          </Card>
        </>
      )}
    </TabScreen>
  );
}

const styles = StyleSheet.create({
  header: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between' },
  headerActions: { flexDirection: 'row', alignItems: 'center', gap: space.sm },
});
