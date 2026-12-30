import type { DateRange } from './analytics';
import { sumTotals } from './analytics';
import type { CategoryId, IsoDate, Transaction, TransactionType } from './types';

export type SortOrder = 'newest' | 'oldest' | 'largest' | 'smallest';

export interface HistoryFilter {
  query: string;
  type: TransactionType | null;
  categories: readonly CategoryId[];
  range: DateRange | null;
  sort: SortOrder;
}

export const EMPTY_FILTER: HistoryFilter = {
  query: '',
  type: null,
  categories: [],
  range: null,
  sort: 'newest',
};

/** Сначала новые; внутри дня — в порядке добавления. */
export function compareNewest(a: Transaction, b: Transaction): number {
  return b.date.localeCompare(a.date) || b.createdAt.localeCompare(a.createdAt);
}

const COMPARATORS: Record<SortOrder, (a: Transaction, b: Transaction) => number> = {
  newest: compareNewest,
  oldest: (a, b) => compareNewest(b, a),
  largest: (a, b) => b.amount - a.amount || compareNewest(a, b),
  smallest: (a, b) => a.amount - b.amount || compareNewest(a, b),
};

const fold = (text: string) => text.toLowerCase().replace(/ё/g, 'е').trim();

/**
 * `titleOf` возвращает видимое название операции: у операций без названия это имя категории,
 * и поиск должен находить их по тому, что пользователь видит на экране.
 */
export function filterTransactions(
  transactions: readonly Transaction[],
  filter: HistoryFilter,
  titleOf: (t: Transaction) => string,
): Transaction[] {
  const query = fold(filter.query);
  return transactions
    .filter(
      (t) =>
        (!filter.type || t.type === filter.type) &&
        (filter.categories.length === 0 || filter.categories.includes(t.categoryId)) &&
        (!filter.range || (t.date >= filter.range.from && t.date <= filter.range.to)) &&
        (!query || fold(titleOf(t)).includes(query)),
    )
    .sort(COMPARATORS[filter.sort]);
}

export type HistoryRow =
  | { kind: 'month'; key: string; date: IsoDate; income: number; expense: number }
  | { kind: 'day'; key: string; date: IsoDate; income: number; expense: number }
  | { kind: 'transaction'; key: string; transaction: Transaction; first: boolean; last: boolean };

/** Плоский список для FlatList: месяц → день → операции. При сортировке по сумме группировки нет. */
export function buildHistoryRows(sorted: readonly Transaction[], sort: SortOrder): HistoryRow[] {
  if (sort === 'largest' || sort === 'smallest') {
    return sorted.map((transaction, i) => ({
      kind: 'transaction',
      key: transaction.id,
      transaction,
      first: i === 0,
      last: i === sorted.length - 1,
    }));
  }

  const rows: HistoryRow[] = [];
  const groupBy = (list: readonly Transaction[], keyOf: (t: Transaction) => string) => {
    const groups = new Map<string, Transaction[]>();
    for (const t of list) {
      const group = groups.get(keyOf(t));
      if (group) group.push(t);
      else groups.set(keyOf(t), [t]);
    }
    return groups;
  };

  for (const [month, monthItems] of groupBy(sorted, (t) => t.date.slice(0, 7))) {
    rows.push({ kind: 'month', key: `m-${month}`, date: `${month}-01`, ...sumTotals(monthItems) });
    for (const [day, dayItems] of groupBy(monthItems, (t) => t.date)) {
      rows.push({ kind: 'day', key: `d-${day}`, date: day, ...sumTotals(dayItems) });
      dayItems.forEach((transaction, i) =>
        rows.push({
          kind: 'transaction',
          key: transaction.id,
          transaction,
          first: i === 0,
          last: i === dayItems.length - 1,
        }),
      );
    }
  }
  return rows;
}
