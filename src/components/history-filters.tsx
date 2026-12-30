import { useState } from 'react';
import { Modal, Pressable, ScrollView, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { getPeriod, type DateRange } from '@/domain/analytics';
import { categoriesFor } from '@/domain/categories';
import { addDays } from '@/domain/dates';
import { EMPTY_FILTER, type HistoryFilter, type SortOrder } from '@/domain/history';
import type { CategoryId } from '@/domain/types';
import { useStrings } from '@/i18n';
import { formatDay } from '@/i18n/format';
import { MAX_CONTENT_WIDTH, radius, space, useColors } from '@/theme';

import { AppText } from './app-text';
import { Button, IconButton } from './buttons';
import { DateDialog } from './dialogs';
import { X } from './icons';
import { Chip } from './inputs';

interface HistoryFiltersProps {
  visible: boolean;
  filter: HistoryFilter;
  today: string;
  onApply: (filter: HistoryFilter) => void;
  onClose: () => void;
}

const SORTS: SortOrder[] = ['newest', 'oldest', 'largest', 'smallest'];

export function HistoryFilters({ visible, ...props }: HistoryFiltersProps) {
  return (
    <Modal visible={visible} transparent animationType="slide" onRequestClose={props.onClose} statusBarTranslucent>
      {/* Содержимое создаётся заново при каждом открытии и начинает с применённых фильтров. */}
      {visible ? <FiltersSheet {...props} /> : null}
    </Modal>
  );
}

function FiltersSheet({ filter, today, onApply, onClose }: Omit<HistoryFiltersProps, 'visible'>) {
  const colors = useColors();
  const s = useStrings();
  const insets = useSafeAreaInsets();
  const [draft, setDraft] = useState(filter);
  const [editing, setEditing] = useState<'from' | 'to' | null>(null);

  const presets: { label: string; range: DateRange | null }[] = [
    { label: s.history.anyDate, range: null },
    { label: s.history.last7, range: { from: addDays(today, -6), to: today } },
    { label: s.history.thisMonth, range: getPeriod('month', today) },
    { label: s.history.lastMonth, range: getPeriod('month', today, -1) },
  ];
  const sameRange = (a: DateRange | null, b: DateRange | null) => a?.from === b?.from && a?.to === b?.to;

  const available = [
    ...(draft.type !== 'income' ? categoriesFor('expense') : []),
    ...(draft.type !== 'expense' ? categoriesFor('income') : []),
  ];
  const toggleCategory = (id: CategoryId) =>
    setDraft({
      ...draft,
      categories: draft.categories.includes(id)
        ? draft.categories.filter((c) => c !== id)
        : [...draft.categories, id],
    });

  const setBoundary = (date: string) => {
    const current = draft.range ?? { from: date, to: today };
    const range = editing === 'from' ? { ...current, from: date } : { ...current, to: date };
    // Если границы перепутаны, меняем их местами, а не показываем пустой список.
    setDraft({ ...draft, range: range.from <= range.to ? range : { from: range.to, to: range.from } });
  };

  // «Другое» есть и у доходов, и у расходов — в общем списке уточняем, где чьё.
  const labelOf = (id: CategoryId) => {
    if (draft.type) return s.categories[id];
    if (id === 'other_expense') return `${s.categories[id]} (${s.common.expense.toLowerCase()})`;
    if (id === 'other_income') return `${s.categories[id]} (${s.common.income.toLowerCase()})`;
    return s.categories[id];
  };

  return (
    <View style={styles.host}>
      <Pressable
        accessibilityLabel={s.common.close}
        onPress={onClose}
        style={[StyleSheet.absoluteFill, { backgroundColor: colors.overlay }]}
      />
      <View
        accessibilityViewIsModal
        style={[styles.sheet, { backgroundColor: colors.background, paddingBottom: Math.max(insets.bottom, space.lg) }]}
      >
        <View style={styles.header}>
          <AppText variant="heading">{s.history.filters}</AppText>
          <IconButton icon={X} label={s.common.close} onPress={onClose} />
        </View>
        <ScrollView style={styles.scroll} contentContainerStyle={styles.content}>
          <AppText variant="smallStrong" secondary>
            {s.history.period}
          </AppText>
          <View style={styles.chips}>
            {presets.map((p) => (
              <Chip
                key={p.label}
                label={p.label}
                selected={sameRange(draft.range, p.range)}
                onPress={() => setDraft({ ...draft, range: p.range })}
              />
            ))}
          </View>
          <View style={styles.chips}>
            {(['from', 'to'] as const).map((edge) => (
              <Button
                key={edge}
                kind="secondary"
                title={`${s.history[edge]}: ${draft.range ? formatDay(s, draft.range[edge], today) : '—'}`}
                onPress={() => setEditing(edge)}
                style={styles.boundary}
              />
            ))}
          </View>
          <AppText variant="smallStrong" secondary>
            {s.history.sort}
          </AppText>
          <View style={styles.chips}>
            {SORTS.map((sort) => (
              <Chip
                key={sort}
                label={s.history.sorts[sort]}
                selected={draft.sort === sort}
                onPress={() => setDraft({ ...draft, sort })}
              />
            ))}
          </View>
          <AppText variant="smallStrong" secondary>
            {s.history.categories}
          </AppText>
          <View style={styles.chips}>
            {available.map((id) => (
              <Chip
                key={id}
                label={labelOf(id)}
                selected={draft.categories.includes(id)}
                onPress={() => toggleCategory(id)}
              />
            ))}
          </View>
        </ScrollView>
        <View style={styles.footer}>
          <Button
            kind="secondary"
            title={s.history.reset}
            onPress={() => setDraft({ ...EMPTY_FILTER, query: draft.query, type: draft.type })}
            style={styles.flex}
          />
          <Button title={s.history.apply} onPress={() => onApply(draft)} style={styles.flex} />
        </View>
        <DateDialog
          // Ключ открывает календарь на месяце выбранной границы.
          key={editing ?? 'closed'}
          visible={editing !== null}
          value={(editing && draft.range?.[editing]) || today}
          max={editing === 'to' && draft.range && draft.range.to > today ? draft.range.to : today}
          onSelect={setBoundary}
          onClose={() => setEditing(null)}
        />
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  host: { flex: 1, justifyContent: 'flex-end', alignItems: 'center' },
  sheet: {
    width: '100%',
    maxWidth: MAX_CONTENT_WIDTH,
    maxHeight: '88%',
    borderTopLeftRadius: radius.xl,
    borderTopRightRadius: radius.xl,
    paddingTop: space.md,
  },
  header: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    paddingLeft: space.lg,
    paddingRight: space.sm,
  },
  scroll: { flexShrink: 1 },
  content: { padding: space.lg, gap: space.md },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: space.sm },
  boundary: { flex: 1, minHeight: 46, paddingHorizontal: space.sm },
  footer: { flexDirection: 'row', gap: space.sm, paddingHorizontal: space.lg, paddingTop: space.sm },
});
