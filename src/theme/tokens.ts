import type { TextStyle } from 'react-native';

export const space = { xs: 4, sm: 8, md: 12, lg: 16, xl: 20, xxl: 28 } as const;
export const radius = { sm: 10, md: 14, lg: 20, xl: 26, full: 999 } as const;

export const fonts = {
  regular: 'Onest_400Regular',
  medium: 'Onest_500Medium',
  semibold: 'Onest_600SemiBold',
  bold: 'Onest_700Bold',
} as const;

/** На планшетах и в браузере содержимое остаётся колонкой читаемой ширины. */
export const MAX_CONTENT_WIDTH = 600;
/** Убирает рамку браузера: фокус показывает сама карточка поля. В типах React Native значения `none` нет. */
export const NO_OUTLINE = { outlineStyle: 'none' } as unknown as TextStyle;
/** Минимальный размер области касания. */
export const TOUCH = 44;
