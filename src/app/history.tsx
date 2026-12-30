import { router, useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { FlatList, StyleSheet, TextInput, View } from 'react-native';

import { AppText } from '@/components/app-text';
import { IconButton } from '@/components/buttons';
import { HistoryFilters } from '@/components/history-filters';
import { ReceiptText, Search, SlidersHorizontal, X } from '@/components/icons';
import { Segmented } from '@/components/inputs';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { Divider, EmptyState } from '@/components/surfaces';
import { TransactionRow } from '@/components/transaction-row';
import { isCategoryOf } from '@/domain/categories';
import { isIsoDate } from '@/domain/dates';
import { buildHistoryRows, EMPTY_FILTER, filterTransactions, type HistoryFilter, type HistoryRow } from '@/domain/history';
import type { TransactionType } from '@/domain/types';
import { useMoney } from '@/hooks/use-money';
import { useToday } from '@/hooks/use-today';
import { useStrings } from '@/i18n';
import { formatDayWithWeekday, formatMonth, formatRange, transactionTitle } from '@/i18n/format';
import { useFinance } from '@/state/finance';
import { fonts, NO_OUTLINE, radius, space, useColors } from '@/theme';

type HistoryParams = { category?: string; from?: string; to?: string };

/** Аналитика и главная открывают историю уже отфильтрованной; параметры ссылки проверяются. */
function filterFromParams({ category, from, to }: HistoryParams): HistoryFilter {
  return {
    ...EMPTY_FILTER,
    type: isCategoryOf('expense', category) ? 'expense' : null,
    categories: isCategoryOf('expense', category) ? [category] : [],
    range: isIsoDate(from) && isIsoDate(to) && from <= to ? { from, to } : null,
  };
}

export default function HistoryScreen() {
  const s = useStrings();
  const colors = useColors();
  const today = useToday();
  const { money } = useMoney();
  const params = useLocalSearchParams<HistoryParams>();
  const transactions = useFinance((state) => state.transactions);
  const [filter, setFilter] = useState(() => filterFromParams(params));
  const [filtersOpen, setFiltersOpen] = useState(false);

  const found = filterTransactions(transactions, filter, (t) => transactionTitle(s, t));
  const rows = buildHistoryRows(found, filter.sort);
  const grouped = filter.sort === 'newest' || filter.sort === 'oldest';
  const details = [
    filter.range ? formatRange(s, filter.range, today) : null,
    filter.categories.length > 0 ? filter.categories.map((id) => s.categories[id]).join(', ') : null,
    filter.sort !== 'newest' ? s.history.sorts[filter.sort] : null,
  ].filter(Boolean);

  const changeType = (value: TransactionType | 'all') => {
    const type = value === 'all' ? null : value;
    setFilter({
      ...filter,
      type,
      // Категории другого типа дали бы заведомо пустой список.
      categories: type ? filter.categories.filter((id) => isCategoryOf(type, id)) : filter.categories,
    });
  };

  const renderRow = ({ item }: { item: HistoryRow }) => {
    if (item.kind === 'month') {
      return (
        <View style={styles.month}>
          <AppText variant="heading" accessibilityRole="header">
            {formatMonth(s, item.date)}
          </AppText>
          <View style={styles.monthTotals}>
            {item.income > 0 ? (
              <AppText variant="small" color={colors.accentText}>
                {money(item.income, { signed: true })}
              </AppText>
            ) : null}
            {item.expense > 0 ? (
              <AppText variant="small" secondary>
                {money(-item.expense)}
              </AppText>
            ) : null}
          </View>
        </View>
      );
    }
    if (item.kind === 'day') {
      return (
        <View style={styles.day}>
          <AppText variant="smallStrong" secondary>
            {formatDayWithWeekday(s, item.date, today)}
          </AppText>
          <AppText variant="smallStrong" secondary>
            {money(item.income - item.expense, { signed: true })}
          </AppText>
        </View>
      );
    }
    return (
      <View
        style={[
          styles.item,
          { backgroundColor: colors.card, borderColor: colors.border },
          item.first && styles.itemFirst,
          item.last && styles.itemLast,
        ]}
      >
        {item.first ? null : <Divider />}
        <TransactionRow transaction={item.transaction} today={today} showDate={!grouped} />
      </View>
    );
  };

  return (
    <ScreenFrame>
      <ScreenHeader
        title={s.history.title}
        right={
          <IconButton
            icon={SlidersHorizontal}
            label={s.history.filters}
            badge={details.length > 0}
            onPress={() => setFiltersOpen(true)}
          />
        }
      />
      <View style={styles.controls}>
        <View style={[styles.search, { backgroundColor: colors.card, borderColor: colors.border }]}>
          <Search size={18} color={colors.textSecondary} />
          <TextInput
            accessibilityLabel={s.history.search}
            placeholder={s.history.search}
            placeholderTextColor={colors.textSecondary}
            value={filter.query}
            onChangeText={(query) => setFilter({ ...filter, query })}
            autoCorrect={false}
            returnKeyType="search"
            style={[styles.searchInput, NO_OUTLINE, { color: colors.text }]}
          />
          {filter.query ? (
            <IconButton icon={X} label={s.history.clearSearch} onPress={() => setFilter({ ...filter, query: '' })} />
          ) : null}
        </View>
        <Segmented
          value={filter.type ?? 'all'}
          onChange={changeType}
          options={[
            { value: 'all', label: s.common.all },
            { value: 'expense', label: s.common.expenses },
            { value: 'income', label: s.common.incomes },
          ]}
        />
        <AppText variant="small" secondary numberOfLines={2}>
          {[s.common.operations(found.length), ...details].join(' · ')}
        </AppText>
      </View>
      <FlatList
        data={rows}
        keyExtractor={(row) => row.key}
        renderItem={renderRow}
        contentContainerStyle={styles.list}
        keyboardShouldPersistTaps="handled"
        keyboardDismissMode="on-drag"
        initialNumToRender={16}
        ListEmptyComponent={
          transactions.length === 0 ? (
            <EmptyState
              icon={ReceiptText}
              title={s.history.emptyTitle}
              text={s.history.emptyText}
              action={{ title: s.home.emptyAction, onPress: () => router.push('/transaction/form') }}
            />
          ) : (
            <EmptyState
              icon={Search}
              title={s.history.notFoundTitle}
              text={s.history.notFoundText}
              action={{ title: s.history.reset, onPress: () => setFilter(EMPTY_FILTER) }}
            />
          )
        }
      />
      <HistoryFilters
        visible={filtersOpen}
        filter={filter}
        today={today}
        onApply={(next) => {
          setFilter(next);
          setFiltersOpen(false);
        }}
        onClose={() => setFiltersOpen(false)}
      />
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  controls: { paddingHorizontal: space.lg, paddingBottom: space.sm, gap: space.md },
  search: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: space.sm,
    minHeight: 48,
    borderWidth: 1,
    borderRadius: radius.md,
    paddingLeft: space.lg,
  },
  searchInput: {
    flex: 1,
    minWidth: 0,
    paddingVertical: space.md,
    fontFamily: fonts.regular,
    fontSize: 16,
  },
  list: { paddingHorizontal: space.lg, paddingBottom: space.xxl, flexGrow: 1 },
  month: {
    flexDirection: 'row',
    flexWrap: 'wrap',
    alignItems: 'baseline',
    justifyContent: 'space-between',
    columnGap: space.md,
    paddingTop: space.xl,
  },
  monthTotals: { flexDirection: 'row', gap: space.md },
  day: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    gap: space.md,
    paddingTop: space.lg,
    paddingBottom: space.sm,
  },
  item: { borderLeftWidth: 1, borderRightWidth: 1, paddingHorizontal: space.lg },
  itemFirst: { borderTopWidth: 1, borderTopLeftRadius: radius.lg, borderTopRightRadius: radius.lg },
  itemLast: { borderBottomWidth: 1, borderBottomLeftRadius: radius.lg, borderBottomRightRadius: radius.lg },
});
