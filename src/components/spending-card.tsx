import { useState } from 'react';
import { StyleSheet, View } from 'react-native';

import { bucketize } from '@/domain/analytics';
import { addDays, dateParts, weekdayIndex } from '@/domain/dates';
import type { Transaction } from '@/domain/types';
import { useMoney } from '@/hooks/use-money';
import { useStrings } from '@/i18n';
import { formatDayWithWeekday } from '@/i18n/format';
import { space, useColors } from '@/theme';

import { AppText } from './app-text';
import { BarChart } from './charts/bar-chart';
import { Segmented } from './inputs';
import { Card, SectionHeader } from './surfaces';

/** Динамика расходов на главной: последние 7 или 30 дней, включая сегодня. */
export function SpendingCard({ transactions, today }: { transactions: Transaction[]; today: string }) {
  const colors = useColors();
  const s = useStrings();
  const { money, compact } = useMoney();
  const [period, setPeriod] = useState<'week' | 'month'>('week');
  const days = period === 'week' ? 7 : 30;
  const buckets = bucketize(transactions, { from: addDays(today, 1 - days), to: today }, 'day');
  const total = buckets.reduce((sum, b) => sum + b.expense, 0);
  return (
    <Card style={styles.card}>
      <SectionHeader title={s.home.spending} />
      <Segmented
        value={period}
        onChange={setPeriod}
        options={[
          { value: 'week', label: s.home.week },
          { value: 'month', label: s.home.month },
        ]}
      />
      <View>
        <AppText variant="title">{money(total)}</AppText>
        <AppText variant="small" secondary>
          {total > 0 ? s.home.lastDays(days) : s.home.noSpending}
        </AppText>
      </View>
      {total > 0 ? (
        <BarChart
          key={period}
          series={[{ name: s.common.expenses, color: colors.accent }]}
          data={buckets.map((b, i) => ({
            key: b.from,
            label:
              period === 'week'
                ? (s.weekdaysShort[weekdayIndex(b.from)] ?? '')
                : (days - 1 - i) % 7 === 0
                  ? String(dateParts(b.from).day)
                  : '',
            title: formatDayWithWeekday(s, b.from, today),
            values: [b.expense],
          }))}
          formatValue={money}
          formatTick={compact}
          summary={`${s.home.spending} ${s.home.lastDays(days)}: ${money(total)}`}
        />
      ) : null}
    </Card>
  );
}

const styles = StyleSheet.create({ card: { gap: space.md } });
