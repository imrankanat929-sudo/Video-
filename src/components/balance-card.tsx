import { useState } from 'react';
import { Pressable, StyleSheet, View } from 'react-native';

import { CURRENCY_SYMBOLS } from '@/domain/currencies';
import { useMoney } from '@/hooks/use-money';
import { useStrings } from '@/i18n';
import { financeStore } from '@/state/finance';
import { showToast } from '@/state/toast';
import { radius, space, useColors } from '@/theme';

import { AppText } from './app-text';
import { IconButton } from './buttons';
import { CurrencyDialog } from './currency-dialog';
import { ArrowDownLeft, ArrowUpRight, ChevronDown, Eye, EyeOff, type IconType } from './icons';
import { Ornament } from './logo';

interface BalanceCardProps {
  balance: number;
  income: number;
  expense: number;
  month: string;
}

export function BalanceCard({ balance, income, expense, month }: BalanceCardProps) {
  const colors = useColors();
  const s = useStrings();
  const { money, hidden, currency } = useMoney();
  const [choosing, setChoosing] = useState(false);
  const toggle = () =>
    financeStore
      .getState()
      .updateSettings({ hideAmounts: !hidden })
      .catch(() => showToast(s.common.saveFailed, 'error'));
  return (
    <View style={[styles.card, { backgroundColor: colors.hero }]}>
      <View style={styles.ornament}>
        <Ornament color={colors.heroOrnament} />
      </View>
      <View style={styles.top}>
        <AppText variant="smallStrong" color={colors.onHeroSecondary}>
          {s.home.balance}
        </AppText>
        <IconButton
          icon={hidden ? EyeOff : Eye}
          label={hidden ? s.home.show : s.home.hide}
          color={colors.onHeroSecondary}
          onPress={toggle}
        />
        <Pressable
          accessibilityRole="button"
          accessibilityLabel={s.currency.change(s.currencies[currency])}
          hitSlop={8}
          onPress={() => setChoosing(true)}
          style={({ pressed }) => [styles.currency, { backgroundColor: colors.heroOrnament, opacity: pressed ? 0.7 : 1 }]}
        >
          <AppText variant="smallStrong" color={colors.onHero}>
            {CURRENCY_SYMBOLS[currency]} {currency}
          </AppText>
          <ChevronDown size={15} color={colors.onHero} />
        </Pressable>
      </View>
      <AppText
        variant="hero"
        color={colors.onHero}
        numberOfLines={1}
        adjustsFontSizeToFit
        maxFontSizeMultiplier={1.1}
        accessibilityLabel={hidden ? s.common.hiddenAmount : undefined}
      >
        {money(balance)}
      </AppText>
      <View style={styles.totals}>
        <Total icon={ArrowDownLeft} label={s.home.incomeOf(month)} value={money(income)} />
        <Total icon={ArrowUpRight} label={s.home.expenseOf(month)} value={money(expense)} />
      </View>
      <CurrencyDialog visible={choosing} onClose={() => setChoosing(false)} />
    </View>
  );
}

function Total({ icon: Icon, label, value }: { icon: IconType; label: string; value: string }) {
  const colors = useColors();
  return (
    <View style={styles.total}>
      <View style={styles.totalLabel}>
        <Icon size={14} color={colors.onHeroSecondary} />
        <AppText variant="small" color={colors.onHeroSecondary} numberOfLines={1} style={styles.shrink}>
          {label}
        </AppText>
      </View>
      <AppText variant="heading" color={colors.onHero} numberOfLines={1} adjustsFontSizeToFit>
        {value}
      </AppText>
    </View>
  );
}

const styles = StyleSheet.create({
  card: { borderRadius: radius.xl, padding: space.xl, overflow: 'hidden' },
  ornament: { position: 'absolute', right: -18, top: -14, opacity: 0.55, pointerEvents: 'none' },
  top: { flexDirection: 'row', alignItems: 'center', gap: space.xs, marginTop: -space.sm },
  currency: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
    marginLeft: 'auto',
    paddingHorizontal: space.md,
    paddingVertical: 6,
    borderRadius: radius.full,
  },
  totals: { flexDirection: 'row', gap: space.lg, marginTop: space.xl },
  total: { flex: 1, gap: 2 },
  totalLabel: { flexDirection: 'row', alignItems: 'center', gap: 5 },
  shrink: { flexShrink: 1 },
});
