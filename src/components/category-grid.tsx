import { router } from 'expo-router';
import { Pressable, StyleSheet, View } from 'react-native';

import { EXPENSE_CATEGORIES } from '@/domain/categories';
import type { DateRange } from '@/domain/analytics';
import type { ExpenseCategoryId } from '@/domain/types';
import { useMoney } from '@/hooks/use-money';
import { useStrings } from '@/i18n';
import { space } from '@/theme';

import { AppText } from './app-text';
import { CategoryIcon } from './category-icon';

interface CategoryGridProps {
  amounts: Record<ExpenseCategoryId, number>;
  range: DateRange;
}

/** Все категории расходов с суммой за период; касание открывает историю категории. */
export function CategoryGrid({ amounts, range }: CategoryGridProps) {
  const s = useStrings();
  const { compact, money } = useMoney();
  return (
    <View style={styles.grid}>
      {EXPENSE_CATEGORIES.map((id) => (
        <Pressable
          key={id}
          accessibilityRole="button"
          accessibilityLabel={`${s.categories[id]}: ${money(amounts[id])}`}
          onPress={() => router.push({ pathname: '/history', params: { category: id, from: range.from, to: range.to } })}
          style={({ pressed }) => [styles.tile, pressed && { opacity: 0.6 }]}
        >
          <CategoryIcon id={id} size={46} />
          <AppText variant="tiny" secondary numberOfLines={1} maxFontSizeMultiplier={1.1}>
            {s.categories[id]}
          </AppText>
          <AppText variant="smallStrong" secondary={amounts[id] === 0} numberOfLines={1} maxFontSizeMultiplier={1.1}>
            {compact(amounts[id])}
          </AppText>
        </Pressable>
      ))}
    </View>
  );
}

const styles = StyleSheet.create({
  grid: { flexDirection: 'row', flexWrap: 'wrap', rowGap: space.lg },
  tile: { width: '25%', alignItems: 'center', gap: 3 },
});
