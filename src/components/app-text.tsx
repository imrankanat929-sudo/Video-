import { Text, type TextProps, type TextStyle } from 'react-native';

import { fonts, useColors } from '@/theme';

const VARIANTS = {
  hero: { fontFamily: fonts.semibold, fontSize: 38, lineHeight: 46, letterSpacing: -1 },
  title: { fontFamily: fonts.bold, fontSize: 26, lineHeight: 32, letterSpacing: -0.5 },
  heading: { fontFamily: fonts.semibold, fontSize: 17, lineHeight: 23, letterSpacing: -0.2 },
  body: { fontFamily: fonts.regular, fontSize: 15, lineHeight: 21 },
  strong: { fontFamily: fonts.semibold, fontSize: 15, lineHeight: 21 },
  small: { fontFamily: fonts.regular, fontSize: 13, lineHeight: 18 },
  smallStrong: { fontFamily: fonts.medium, fontSize: 13, lineHeight: 18 },
  tiny: { fontFamily: fonts.medium, fontSize: 11, lineHeight: 14 },
} satisfies Record<string, TextStyle>;

export interface AppTextProps extends TextProps {
  variant?: keyof typeof VARIANTS;
  color?: string;
  secondary?: boolean;
  center?: boolean;
  /** Цифры одинаковой ширины — для столбцов сумм. */
  tabular?: boolean;
}

export function AppText({
  variant = 'body',
  color,
  secondary,
  center,
  tabular,
  style,
  ...props
}: AppTextProps) {
  const colors = useColors();
  return (
    <Text
      maxFontSizeMultiplier={1.4}
      {...props}
      style={[
        VARIANTS[variant],
        { color: color ?? (secondary ? colors.textSecondary : colors.text) },
        center && { textAlign: 'center' },
        tabular && { fontVariant: ['tabular-nums'] },
        style,
      ]}
    />
  );
}
