import { ActivityIndicator, Pressable, StyleSheet, View, type StyleProp, type ViewStyle } from 'react-native';

import { radius, space, TOUCH, useColors } from '@/theme';

import { AppText } from './app-text';
import type { IconType } from './icons';

interface ButtonProps {
  title: string;
  onPress: () => void;
  kind?: 'primary' | 'secondary' | 'danger';
  loading?: boolean;
  icon?: IconType;
  style?: StyleProp<ViewStyle>;
}

export function Button({ title, onPress, kind = 'primary', loading = false, icon: Icon, style }: ButtonProps) {
  const colors = useColors();
  const [background, foreground] = {
    primary: [colors.primary, colors.onPrimary],
    secondary: [colors.subtle, colors.text],
    danger: [colors.dangerSoft, colors.danger],
  }[kind] as [string, string];
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ busy: loading, disabled: loading }}
      disabled={loading}
      onPress={onPress}
      style={({ pressed }) => [
        styles.button,
        { backgroundColor: background, opacity: pressed ? 0.85 : 1, transform: [{ scale: pressed ? 0.985 : 1 }] },
        style,
      ]}
    >
      {loading ? (
        <ActivityIndicator color={foreground} />
      ) : (
        <>
          {Icon ? <Icon size={18} color={foreground} /> : null}
          <AppText variant="strong" color={foreground} center style={styles.shrink}>
            {title}
          </AppText>
        </>
      )}
    </Pressable>
  );
}

interface IconButtonProps {
  icon: IconType;
  label: string;
  onPress: () => void;
  color?: string;
  background?: string;
  disabled?: boolean;
  /** Точка, привлекающая внимание. */
  badge?: boolean;
}

export function IconButton({ icon: Icon, label, onPress, color, background, disabled, badge }: IconButtonProps) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityLabel={label}
      accessibilityState={{ disabled }}
      disabled={disabled}
      onPress={onPress}
      style={({ pressed }) => [
        styles.icon,
        { backgroundColor: background, opacity: disabled ? 0.3 : pressed ? 0.6 : 1 },
      ]}
    >
      <Icon size={22} color={color ?? colors.text} />
      {badge ? (
        <View style={[styles.badge, { backgroundColor: colors.danger, borderColor: colors.background }]} />
      ) : null}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  button: {
    minHeight: 52,
    borderRadius: radius.md,
    paddingHorizontal: space.xl,
    paddingVertical: space.md,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: space.sm,
  },
  shrink: { flexShrink: 1 },
  icon: {
    width: TOUCH,
    height: TOUCH,
    borderRadius: radius.full,
    alignItems: 'center',
    justifyContent: 'center',
  },
  badge: { position: 'absolute', top: 9, right: 10, width: 11, height: 11, borderRadius: 6, borderWidth: 2 },
});
