import { ScrollView, View } from 'react-native';

import { BudgetRow } from '@/components/budget-row';
import { Bell } from '@/components/icons';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { Card, Divider, EmptyState } from '@/components/surfaces';
import { budgetAlerts, budgetStatuses } from '@/domain/budgets';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { useFinance } from '@/state/finance';
import { space } from '@/theme';

export default function AlertsScreen() {
  const s = useStrings();
  const today = useToday();
  const transactions = useFinance((state) => state.transactions);
  const budgets = useFinance((state) => state.budgets);
  const alerts = budgetAlerts(budgetStatuses(budgets, transactions, today));
  return (
    <ScreenFrame>
      <ScreenHeader title={s.alerts.title} />
      <ScrollView contentContainerStyle={{ padding: space.lg }}>
        <Card>
          {alerts.length === 0 ? (
            <EmptyState icon={Bell} title={s.alerts.emptyTitle} text={s.alerts.emptyText} />
          ) : (
            alerts.map((status, i) => (
              <View key={status.id}>
                {i > 0 ? <Divider /> : null}
                <BudgetRow status={status} />
              </View>
            ))
          )}
        </Card>
      </ScrollView>
    </ScreenFrame>
  );
}
