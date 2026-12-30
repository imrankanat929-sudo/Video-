import { router } from 'expo-router';
import { useState } from 'react';
import { Pressable, StyleSheet, View } from 'react-native';

import { AppText } from '@/components/app-text';
import { IconButton } from '@/components/buttons';
import { CategoryIcon } from '@/components/category-icon';
import { BarChart } from '@/components/charts/bar-chart';
import { DonutChart } from '@/components/charts/donut-chart';
import { ChartColumn, ChevronLeft, ChevronRight } from '@/components/icons';
import { Segmented } from '@/components/inputs';
import { TabScreen } from '@/components/screen';
import { Card, Divider, EmptyState, SectionHeader } from '@/components/surfaces';
import {
  averageDailyExpense, bucketize, categoryShares, getComparisonRange, getPeriod, inRange, monthlyTrend,
  relativeChange, sumTotals, type DateRange, type PeriodKind,
} from '@/domain/analytics';
import { EXPENSE_CATEGORIES } from '@/domain/categories';
import { dateParts, weekdayIndex } from '@/domain/dates';
import type { Transaction } from '@/domain/types';
import { useMoney } from '@/hooks/use-money';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { formatDayWithWeekday, formatMonth, formatPercent, formatRange, monthShort } from '@/i18n/format';
import { useFinance } from '@/state/finance';
import { categoryColor, space, useColors } from '@/theme';

const TREND_MONTHS = 6;

export default function AnalyticsScreen() {
  const s = useStrings();
  const colors = useColors();
  const today = useToday();
  const transactions = useFinance((state) => state.transactions);
  const [kind, setKind] = useState<PeriodKind>('month');
  const [offset, setOffset] = useState(0);

  const period = getPeriod(kind, today, offset);

  const changeKind = (next: PeriodKind) => {
    setKind(next);
    setOffset(0);
  };

  return (
    <TabScreen title={s.analytics.title}>
      {transactions.length === 0 ? (
        <Card>
          <EmptyState
            icon={ChartColumn}
            title={s.analytics.emptyTitle}
            text={s.analytics.emptyText}
            action={{ title: s.home.emptyAction, onPress: () => router.push('/transaction/form') }}
          />
        </Card>
      ) : (
        <>
          <Segmented
            value={kind}
            onChange={changeKind}
            options={[
              { value: 'week', label: s.analytics.week },
              { value: 'month', label: s.analytics.month },
              { value: 'year', label: s.analytics.year },
            ]}
          />
          <View style={styles.period}>
            <IconButton
              icon={ChevronLeft}
              label={s.analytics.previous}
              background={colors.subtle}
              onPress={() => setOffset(offset - 1)}
            />
            <AppText variant="heading" center style={styles.flex}>
              {formatRange(s, period, today)}
            </AppText>
            <IconButton
              icon={ChevronRight}
              label={s.analytics.next}
              background={colors.subtle}
              disabled={offset >= 0}
              onPress={() => setOffset(offset + 1)}
            />
          </View>
          <SummaryCard {...{ transactions, kind, offset, period, today }} />
          <DistributionCard {...{ transactions, kind, period, today }} />
          <CategoriesCard key={period.from + kind} {...{ transactions, period }} />
          <ComparisonCard {...{ transactions, kind, offset, period, today }} />
          <TrendCard transactions={transactions} end={period.to < today ? period.to : today} />
        </>
      )}
    </TabScreen>
  );
}

interface PeriodProps {
  transactions: Transaction[];
  kind: PeriodKind;
  offset: number;
  period: DateRange;
  today: string;
}

/** Главные цифры периода: сколько потрачено, изменение, среднее и самая затратная категория. */
function SummaryCard({ transactions, kind, offset, period, today }: PeriodProps) {
  const s = useStrings();
  const { money, rounded } = useMoney();
  const current = inRange(transactions, period);
  const { expense } = sumTotals(current);
  const comparison = getComparisonRange(kind, today, offset, today);
  const previous = sumTotals(inRange(transactions, comparison)).expense;
  const change = relativeChange(expense, previous);
  const top = categoryShares(current)[0];
  const previousName = s.analytics.inPeriod(formatRange(s, comparison, today));

  const verdict =
    change === null
      ? expense > 0
        ? s.analytics.noPrevious(previousName)
        : s.analytics.emptyPeriod
      : change === 0
        ? s.analytics.same(previousName)
        : (change > 0 ? s.analytics.more : s.analytics.less)(formatPercent(change), previousName);

  return (
    <Card style={styles.gap}>
      <View>
        <AppText variant="small" secondary>
          {s.analytics.spent}
        </AppText>
        <AppText variant="hero" numberOfLines={1} adjustsFontSizeToFit>
          {money(expense)}
        </AppText>
        <AppText variant="small" secondary>
          {verdict}
        </AppText>
      </View>
      {top ? (
        <>
          <Divider />
          <View style={styles.stats}>
            <View style={styles.flex}>
              <AppText variant="small" secondary>
                {s.analytics.dailyAverage}
              </AppText>
              <AppText variant="heading">{rounded(averageDailyExpense(transactions, period, today))}</AppText>
            </View>
            <View style={styles.flex}>
              <AppText variant="small" secondary>
                {s.analytics.topCategory}
              </AppText>
              <AppText variant="heading" numberOfLines={1}>
                {s.categories[top.categoryId]}
              </AppText>
            </View>
          </View>
        </>
      ) : null}
    </Card>
  );
}

function DistributionCard({ transactions, kind, period, today }: Omit<PeriodProps, 'offset'>) {
  const s = useStrings();
  const colors = useColors();
  const { money, compact } = useMoney();
  const buckets = bucketize(transactions, period, kind === 'year' ? 'month' : 'day');
  const total = buckets.reduce((sum, b) => sum + b.expense, 0);
  if (total === 0) return null;
  const title = kind === 'year' ? s.analytics.byMonth : s.analytics.byDay;

  const labelOf = (date: string) => {
    if (kind === 'week') return s.weekdaysShort[weekdayIndex(date)] ?? '';
    const { day, month } = dateParts(date);
    // Двенадцать подписей не помещаются на узком экране, поэтому подписываем через один.
    if (kind === 'year') return month % 2 === 1 ? monthShort(s, date) : '';
    return day === 1 || day % 5 === 0 ? String(day) : '';
  };

  return (
    <Card>
      <SectionHeader title={title} />
      <BarChart
        key={kind}
        series={[{ name: s.common.expenses, color: colors.accent }]}
        data={buckets.map((b) => ({
          key: b.from,
          label: labelOf(b.from),
          title: kind === 'year' ? formatMonth(s, b.from) : formatDayWithWeekday(s, b.from, today),
          values: [b.expense],
        }))}
        formatValue={money}
        formatTick={compact}
        summary={`${title}, ${formatRange(s, period, today)}: ${money(total)}`}
      />
    </Card>
  );
}

function CategoriesCard({ transactions, period }: Pick<PeriodProps, 'transactions' | 'period'>) {
  const s = useStrings();
  const colors = useColors();
  const { money } = useMoney();
  const [selected, setSelected] = useState<string | null>(null);
  const shares = categoryShares(inRange(transactions, period));
  if (shares.length === 0) return null;
  const total = shares.reduce((sum, item) => sum + item.amount, 0);
  const active = shares.find((item) => item.categoryId === selected);

  return (
    <Card style={styles.gap}>
      <SectionHeader title={s.analytics.byCategory} />
      <DonutChart
        // Секторы идут в постоянном порядке категорий: так соседние цвета остаются различимыми.
        slices={EXPENSE_CATEGORIES.flatMap((id) => {
          const item = shares.find((share) => share.categoryId === id);
          return item ? { key: id, value: item.amount, color: categoryColor(colors, id) } : [];
        })}
        selected={selected}
        onSelect={setSelected}
        summary={shares.map((i) => `${s.categories[i.categoryId]} ${formatPercent(i.share)}`).join(', ')}
      >
        <AppText variant="small" secondary center numberOfLines={1}>
          {active ? s.categories[active.categoryId] : s.analytics.spent}
        </AppText>
        <AppText variant="heading" center numberOfLines={1} adjustsFontSizeToFit>
          {money(active ? active.amount : total)}
        </AppText>
        {active ? (
          <AppText variant="small" secondary>
            {formatPercent(active.share)}
          </AppText>
        ) : null}
      </DonutChart>
      <View>
        {shares.map((item, i) => (
          <View key={item.categoryId}>
            {i > 0 ? <Divider /> : null}
            <Pressable
              accessibilityRole="button"
              accessibilityLabel={`${s.categories[item.categoryId]}: ${money(item.amount)}, ${formatPercent(item.share)}`}
              onPress={() =>
                router.push({
                  pathname: '/history',
                  params: { category: item.categoryId, from: period.from, to: period.to },
                })
              }
              style={({ pressed }) => [styles.categoryRow, pressed && { opacity: 0.6 }]}
            >
              <CategoryIcon id={item.categoryId} size={36} />
              <AppText style={styles.flex} numberOfLines={1}>
                {s.categories[item.categoryId]}
              </AppText>
              <View style={styles.categoryAmount}>
                <AppText variant="strong">
                  {money(item.amount)}
                </AppText>
                <AppText variant="small" secondary>
                  {formatPercent(item.share)}
                </AppText>
              </View>
            </Pressable>
          </View>
        ))}
      </View>
    </Card>
  );
}

/** Доходы и расходы выбранного периода рядом с предыдущим. */
function ComparisonCard({ transactions, kind, offset, period, today }: PeriodProps) {
  const s = useStrings();
  const colors = useColors();
  const { money } = useMoney();
  const comparison = getComparisonRange(kind, today, offset, today);
  const now = sumTotals(inRange(transactions, period));
  const before = sumTotals(inRange(transactions, comparison));
  if (now.income + now.expense + before.income + before.expense === 0) return null;
  const max = Math.max(now.income, now.expense, before.income, before.expense);
  const currentRange = comparison.partial ? { from: period.from, to: today } : period;

  const groups = [
    { title: s.common.expenses, now: now.expense, before: before.expense, color: colors.chartExpense },
    { title: s.common.incomes, now: now.income, before: before.income, color: colors.chartIncome },
  ];
  return (
    <Card style={styles.gap}>
      <SectionHeader title={s.analytics.comparison} />
      {groups.map((group) => (
        <View key={group.title} style={styles.comparison}>
          <AppText variant="strong">{group.title}</AppText>
          {[
            { range: currentRange, value: group.now, opacity: 1 },
            { range: comparison, value: group.before, opacity: 0.45 },
          ].map(({ range, value, opacity }) => (
            <View key={range.from} style={styles.comparisonItem}>
              <View style={styles.comparisonText}>
                <AppText variant="small" secondary style={styles.flex}>
                  {formatRange(s, range, today)}
                </AppText>
                <AppText variant="smallStrong">
                  {money(value)}
                </AppText>
              </View>
              <View
                style={[styles.comparisonBar, { width: `${(value / max) * 100}%`, backgroundColor: group.color, opacity }]}
              />
            </View>
          ))}
        </View>
      ))}
    </Card>
  );
}

function TrendCard({ transactions, end }: { transactions: Transaction[]; end: string }) {
  const s = useStrings();
  const colors = useColors();
  const { money, compact } = useMoney();
  const trend = monthlyTrend(transactions, end, TREND_MONTHS);
  const totals = trend.reduce((sum, b) => ({ income: sum.income + b.income, expense: sum.expense + b.expense }), {
    income: 0,
    expense: 0,
  });
  const empty = totals.income + totals.expense === 0;
  return (
    <Card>
      <SectionHeader title={s.analytics.trend} hint={s.analytics.trendHint} />
      {empty ? (
        <AppText secondary>{s.analytics.noOperations}</AppText>
      ) : (
        <BarChart
          series={[
            { name: s.common.incomes, color: colors.chartIncome },
            { name: s.common.expenses, color: colors.chartExpense },
          ]}
          data={trend.map((b) => ({
            key: b.from,
            label: monthShort(s, b.from),
            title: formatMonth(s, b.from),
            values: [b.income, b.expense],
          }))}
          formatValue={money}
          formatTick={compact}
          summary={`${s.analytics.trend} ${s.analytics.trendHint}. ${s.common.incomes}: ${money(totals.income)}. ${s.common.expenses}: ${money(totals.expense)}`}
        />
      )}
    </Card>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  gap: { gap: space.md },
  period: { flexDirection: 'row', alignItems: 'center', gap: space.sm },
  stats: { flexDirection: 'row', gap: space.lg },
  categoryRow: { flexDirection: 'row', alignItems: 'center', gap: space.md, paddingVertical: space.sm },
  categoryAmount: { alignItems: 'flex-end' },
  comparison: { gap: space.sm },
  comparisonItem: { gap: 4 },
  comparisonText: { flexDirection: 'row', gap: space.md },
  comparisonBar: { height: 10, borderTopRightRadius: 4, borderBottomRightRadius: 4 },
});
