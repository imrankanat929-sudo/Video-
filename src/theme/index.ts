import { useColorScheme } from 'react-native';

import { useFinance } from '@/state/finance';

import { darkColors, lightColors, type Colors } from './colors';

export { categoryColor, type Colors } from './colors';
export * from './tokens';

export function useIsDark(): boolean {
  const preference = useFinance((s) => s.settings.theme);
  const system = useColorScheme();
  return preference === 'system' ? system === 'dark' : preference === 'dark';
}

export function useColors(): Colors {
  return useIsDark() ? darkColors : lightColors;
}
