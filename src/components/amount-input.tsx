import { StyleSheet, TextInput, View } from 'react-native';

import { CURRENCY_SYMBOLS } from '@/domain/currencies';
import { formatAmountInput } from '@/domain/money';
import type { CurrencyCode } from '@/domain/types';
import { fonts, NO_OUTLINE, radius, space, useColors } from '@/theme';

import { AppText } from './app-text';

interface AmountInputProps {
  label: string;
  value: string;
  currency: CurrencyCode;
  onChange: (value: string) => void;
  autoFocus?: boolean;
  invalid?: boolean;
}

/** Крупное поле суммы: форматирует число по мере ввода и показывает знак валюты. */
export function AmountInput({ label, value, currency, onChange, autoFocus, invalid }: AmountInputProps) {
  const colors = useColors();
  return (
    <View
      style={[styles.box, { backgroundColor: colors.card, borderColor: invalid ? colors.danger : colors.border }]}
    >
      <AppText variant="small" secondary>
        {label}
      </AppText>
      <View style={styles.row}>
        <TextInput
          accessibilityLabel={label}
          autoFocus={autoFocus}
          inputMode="decimal"
          placeholder="0"
          placeholderTextColor={colors.textSecondary}
          value={value}
          onChangeText={(text) => onChange(formatAmountInput(text))}
          maxFontSizeMultiplier={1.2}
          style={[styles.input, NO_OUTLINE, { color: colors.text }]}
        />
        <AppText variant="hero" secondary style={styles.currency}>
          {CURRENCY_SYMBOLS[currency]}
        </AppText>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  box: { borderWidth: 1, borderRadius: radius.lg, paddingHorizontal: space.lg, paddingVertical: space.md },
  row: { flexDirection: 'row', alignItems: 'center', gap: space.sm },
  input: {
    flex: 1,
    minWidth: 0,
    paddingVertical: space.xs,
    fontFamily: fonts.semibold,
    fontSize: 36,
    letterSpacing: -0.8,
  },
  currency: { fontSize: 30, lineHeight: 38 },
});
