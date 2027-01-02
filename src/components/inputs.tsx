import { useState } from 'react';
import { Pressable, StyleSheet, TextInput, View, type TextInputProps } from 'react-native';

import { MAX_PASSWORD_LENGTH } from '@/auth/password';
import { useStrings } from '@/i18n';
import { fonts, NO_OUTLINE, radius, space, TOUCH, useColors } from '@/theme';

import { AppText } from './app-text';

interface SegmentedProps<T extends string> {
  options: readonly { value: T; label: string; accessibilityLabel?: string }[];
  value: T;
  onChange: (value: T) => void;
}

export function Segmented<T extends string>({ options, value, onChange }: SegmentedProps<T>) {
  const colors = useColors();
  return (
    <View accessibilityRole="radiogroup" style={[styles.segmented, { backgroundColor: colors.subtle }]}>
      {options.map((option) => {
        const selected = option.value === value;
        return (
          <Pressable
            key={option.value}
            accessibilityRole="radio"
            accessibilityLabel={option.accessibilityLabel}
            accessibilityState={{ checked: selected }}
            onPress={() => onChange(option.value)}
            style={[styles.segment, selected && { backgroundColor: colors.raised, boxShadow: '0 1px 4px rgba(4, 24, 16, 0.14)' }]}
          >
            <AppText variant="smallStrong" secondary={!selected} numberOfLines={1} center>
              {option.label}
            </AppText>
          </Pressable>
        );
      })}
    </View>
  );
}

interface ChipProps {
  label: string;
  selected: boolean;
  onPress: () => void;
}

export function Chip({ label, selected, onPress }: ChipProps) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      accessibilityState={{ selected }}
      hitSlop={{ top: 4, bottom: 4 }}
      onPress={onPress}
      style={[
        styles.chip,
        {
          backgroundColor: selected ? colors.accentSoft : colors.card,
          borderColor: selected ? colors.accent : colors.border,
        },
      ]}
    >
      <AppText variant="smallStrong" color={selected ? colors.accentText : colors.text}>
        {label}
      </AppText>
    </Pressable>
  );
}

interface FieldProps extends TextInputProps {
  label: string;
}

export function Field({ label, style, ...props }: FieldProps) {
  const colors = useColors();
  const [focused, setFocused] = useState(false);
  return (
    <View style={styles.field}>
      <AppText variant="smallStrong" secondary>
        {label}
      </AppText>
      <TextInput
        accessibilityLabel={label}
        placeholderTextColor={colors.textSecondary}
        maxFontSizeMultiplier={1.4}
        {...props}
        onFocus={(e) => {
          setFocused(true);
          props.onFocus?.(e);
        }}
        onBlur={(e) => {
          setFocused(false);
          props.onBlur?.(e);
        }}
        style={[
          styles.input,
          NO_OUTLINE,
          { color: colors.text, backgroundColor: colors.card, borderColor: focused ? colors.accent : colors.border },
          props.multiline && styles.multiline,
          style,
        ]}
      />
    </View>
  );
}

interface PasswordFieldProps extends FieldProps {
  hint?: string;
  /** Для нового пароля телефон предложит придумать и запомнить надёжный. */
  isNew?: boolean;
}

export function PasswordField({ hint, isNew = false, ...props }: PasswordFieldProps) {
  const colors = useColors();
  const s = useStrings();
  const [visible, setVisible] = useState(false);
  return (
    <View style={styles.password}>
      <Field
        secureTextEntry={!visible}
        autoCapitalize="none"
        autoCorrect={false}
        autoComplete={isNew ? 'new-password' : 'current-password'}
        textContentType={isNew ? 'newPassword' : 'password'}
        maxLength={MAX_PASSWORD_LENGTH}
        {...props}
      />
      {hint ? (
        <AppText variant="small" secondary>
          {hint}
        </AppText>
      ) : null}
      <AppText
        variant="smallStrong"
        color={colors.accentText}
        accessibilityRole="button"
        onPress={() => setVisible(!visible)}
      >
        {visible ? s.account.hidePassword : s.account.showPassword}
      </AppText>
    </View>
  );
}

export function FieldError({ children }: { children: string }) {
  const colors = useColors();
  return (
    <AppText variant="smallStrong" color={colors.danger} accessibilityRole="alert" accessibilityLiveRegion="polite">
      {children}
    </AppText>
  );
}

const styles = StyleSheet.create({
  password: { gap: space.sm },
  segmented: { flexDirection: 'row', borderRadius: radius.md, padding: 4 },
  segment: {
    flex: 1,
    minHeight: TOUCH - 6,
    borderRadius: radius.sm,
    alignItems: 'center',
    justifyContent: 'center',
    paddingHorizontal: space.sm,
  },
  chip: {
    minHeight: 38,
    paddingHorizontal: 14,
    borderRadius: radius.full,
    borderWidth: 1,
    alignItems: 'center',
    justifyContent: 'center',
  },
  field: { gap: 6 },
  input: {
    minHeight: 50,
    borderWidth: 1,
    borderRadius: radius.md,
    paddingHorizontal: space.lg,
    paddingVertical: space.md,
    fontFamily: fonts.regular,
    fontSize: 16,
  },
  multiline: { minHeight: 84, textAlignVertical: 'top' },
});
