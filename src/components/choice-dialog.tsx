import { Pressable, StyleSheet, View } from 'react-native';

import { space, useColors } from '@/theme';

import { AppText } from './app-text';
import { Dialog } from './dialogs';
import { Check } from './icons';
import { Divider } from './surfaces';

interface ChoiceDialogProps<T extends string> {
  visible: boolean;
  title: string;
  hint?: string;
  options: readonly { value: T; label: string; mark?: string }[];
  value: T;
  onSelect: (value: T) => void;
  onClose: () => void;
}

export function ChoiceDialog<T extends string>({ visible, title, hint, options, value, onSelect, onClose }: ChoiceDialogProps<T>) {
  const colors = useColors();
  return (
    <Dialog visible={visible} onClose={onClose}>
      <AppText variant="heading">{title}</AppText>
      {hint ? (
        <AppText variant="small" secondary>
          {hint}
        </AppText>
      ) : null}
      <View accessibilityRole="radiogroup">
        {options.map((option, i) => {
          const selected = option.value === value;
          return (
            <View key={option.value}>
              {i > 0 ? <Divider /> : null}
              <Pressable
                accessibilityRole="radio"
                accessibilityState={{ checked: selected }}
                accessibilityLabel={option.label}
                onPress={() => {
                  onSelect(option.value);
                  onClose();
                }}
                style={({ pressed }) => [styles.option, pressed && { opacity: 0.6 }]}
              >
                {option.mark ? (
                  <AppText variant="heading" color={colors.accentText} center style={styles.mark}>
                    {option.mark}
                  </AppText>
                ) : null}
                <AppText variant={selected ? 'strong' : 'body'} style={styles.label}>
                  {option.label}
                </AppText>
                {selected ? <Check size={20} color={colors.accentText} /> : null}
              </Pressable>
            </View>
          );
        })}
      </View>
    </Dialog>
  );
}

const styles = StyleSheet.create({
  option: { flexDirection: 'row', alignItems: 'center', gap: space.md, minHeight: 52 },
  mark: { width: 28 },
  label: { flex: 1 },
});
