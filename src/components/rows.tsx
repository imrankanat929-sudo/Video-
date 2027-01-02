import { Pressable, StyleSheet, Switch, View } from 'react-native';

import { space, useColors } from '@/theme';

import { AppText } from './app-text';
import { ChevronRight, type IconType } from './icons';

interface ActionRowProps {
  icon?: IconType;
  title: string;
  hint?: string;
  value?: string;
  color?: string;
  chevron?: boolean;
  onPress: () => void;
}

/** Строка настроек, по касанию выполняет действие или открывает экран. */
export function ActionRow({ icon: Icon, title, hint, value, color, chevron, onPress }: ActionRowProps) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      onPress={onPress}
      style={({ pressed }) => [styles.row, pressed && { opacity: 0.6 }]}
    >
      {Icon ? <Icon size={20} color={color ?? colors.textSecondary} /> : null}
      <View style={styles.flex}>
        <AppText color={color}>{title}</AppText>
        {hint ? (
          <AppText variant="small" secondary>
            {hint}
          </AppText>
        ) : null}
      </View>
      {value ? <AppText secondary>{value}</AppText> : null}
      {chevron ? <ChevronRight size={18} color={colors.textSecondary} /> : null}
    </Pressable>
  );
}

interface SwitchRowProps {
  title: string;
  hint?: string;
  value: boolean;
  disabled?: boolean;
  onChange: (value: boolean) => void;
}

export function SwitchRow({ title, hint, value, disabled, onChange }: SwitchRowProps) {
  const colors = useColors();
  return (
    <View style={styles.row}>
      <View style={styles.flex}>
        <AppText>{title}</AppText>
        {hint ? (
          <AppText variant="small" secondary>
            {hint}
          </AppText>
        ) : null}
      </View>
      <Switch
        accessibilityLabel={title}
        value={value}
        disabled={disabled}
        onValueChange={onChange}
        trackColor={{ true: colors.accent, false: colors.border }}
        thumbColor="#FFFFFF"
      />
    </View>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  row: { flexDirection: 'row', alignItems: 'center', gap: space.md, minHeight: 52, paddingVertical: space.sm },
});
