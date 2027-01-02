import { useEffect, useEffectEvent, type ReactNode } from 'react';
import { Platform, Pressable, StyleSheet, View } from 'react-native';

import { useStrings } from '@/i18n';
import { PIN_LENGTH } from '@/security/create-lock-store';
import { space, useColors } from '@/theme';

import { AppText } from './app-text';
import { Delete } from './icons';

interface PinPadProps {
  title: string;
  hint?: string;
  error?: string;
  value: string;
  disabled?: boolean;
  onChange: (value: string) => void;
  /** Кнопка слева от нуля, например вход по биометрии. */
  corner?: ReactNode;
}

const ROWS = [
  ['1', '2', '3'],
  ['4', '5', '6'],
  ['7', '8', '9'],
];

/** Собственная цифровая панель: системная клавиатура могла бы запомнить код или передать его дальше. */
export function PinPad({ title, hint, error, value, disabled = false, onChange, corner }: PinPadProps) {
  const colors = useColors();
  const s = useStrings();

  const add = (digit: string) => {
    if (!disabled && value.length < PIN_LENGTH) onChange(value + digit);
  };
  const erase = () => {
    if (!disabled) onChange(value.slice(0, -1));
  };
  const onKey = useEffectEvent((event: KeyboardEvent) => {
    if (/^\d$/.test(event.key)) add(event.key);
    else if (event.key === 'Backspace') erase();
  });
  useEffect(() => {
    if (Platform.OS !== 'web') return;
    const listener = (event: KeyboardEvent) => onKey(event);
    window.addEventListener('keydown', listener);
    return () => window.removeEventListener('keydown', listener);
  }, []);

  const digitKey = (digit: string) => (
    <Pressable
      key={digit}
      accessibilityRole="button"
      accessibilityLabel={digit}
      accessibilityState={{ disabled }}
      disabled={disabled}
      onPress={() => add(digit)}
      style={({ pressed }) => [
        styles.key,
        { backgroundColor: pressed ? colors.accentSoft : colors.subtle, opacity: disabled ? 0.4 : 1 },
      ]}
    >
      <AppText variant="title" maxFontSizeMultiplier={1.1}>
        {digit}
      </AppText>
    </Pressable>
  );

  return (
    <View style={styles.pad}>
      <AppText variant="title" center accessibilityRole="header">
        {title}
      </AppText>
      <View style={styles.message}>
        <AppText
          center
          secondary={!error}
          color={error ? colors.danger : undefined}
          accessibilityLiveRegion="polite"
          accessibilityRole={error ? 'alert' : undefined}
        >
          {error ?? hint ?? ''}
        </AppText>
      </View>
      <View accessible accessibilityLabel={s.pin.digits(value.length)} style={styles.dots}>
        {Array.from({ length: PIN_LENGTH }, (_, i) => (
          <View
            key={i}
            style={[
              styles.dot,
              { borderColor: error ? colors.danger : colors.accent },
              i < value.length && { backgroundColor: colors.accent },
            ]}
          />
        ))}
      </View>
      <View style={styles.keys}>
        {ROWS.map((row) => (
          <View key={row[0]} style={styles.row}>
            {row.map(digitKey)}
          </View>
        ))}
        <View style={styles.row}>
          <View style={styles.key}>{corner}</View>
          {digitKey('0')}
          <Pressable
            accessibilityRole="button"
            accessibilityLabel={s.pin.erase}
            onPress={erase}
            style={({ pressed }) => [styles.key, pressed && { opacity: 0.5 }]}
          >
            <Delete size={26} color={colors.text} />
          </Pressable>
        </View>
      </View>
    </View>
  );
}

const KEY_SIZE = 72;

const styles = StyleSheet.create({
  pad: { alignItems: 'center', gap: space.md },
  message: { minHeight: 44, justifyContent: 'center', paddingHorizontal: space.xl },
  dots: { flexDirection: 'row', gap: space.lg, marginBottom: space.lg },
  dot: { width: 16, height: 16, borderRadius: 8, borderWidth: 2 },
  keys: { gap: space.md },
  row: { flexDirection: 'row', gap: space.xl },
  key: { width: KEY_SIZE, height: KEY_SIZE, borderRadius: KEY_SIZE / 2, alignItems: 'center', justifyContent: 'center' },
});
