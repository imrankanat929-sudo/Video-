import { StyleSheet, View } from 'react-native';
import Svg, { Path, Rect } from 'react-native-svg';

import { useColors } from '@/theme';

import { AppText } from './app-text';

/** Знак ESAP: буква «E», собранная из трёх столбцов отчёта. */
export function LogoMark({ size = 32 }: { size?: number }) {
  return (
    <Svg width={size} height={size} viewBox="0 0 32 32">
      <Rect width={32} height={32} rx={10} fill="#0B3D2E" />
      <Rect x={8} y={8} width={16} height={4} rx={2} fill="#FFFFFF" />
      <Rect x={8} y={14} width={10} height={4} rx={2} fill="#2BC48A" />
      <Rect x={8} y={20} width={16} height={4} rx={2} fill="#FFFFFF" />
    </Svg>
  );
}

export function Logo() {
  const colors = useColors();
  return (
    <View style={styles.row} accessible accessibilityLabel="ESAP">
      <LogoMark />
      <AppText variant="heading" color={colors.text} style={styles.word}>
        ESAP
      </AppText>
    </View>
  );
}

/** «Қошқар мүйіз» — бараний рог, традиционный казахский мотив, — на карточке баланса. */
export function Ornament({ color, size = 150 }: { color: string; size?: number }) {
  const horn = 'M50 92 V40 C50 16 14 14 12 38 C11 56 36 58 36 42 C36 32 23 32 24 41';
  return (
    <Svg width={size} height={size} viewBox="0 0 100 100" fill="none">
      <Path d={horn} stroke={color} strokeWidth={5} strokeLinecap="round" />
      <Path d={horn} stroke={color} strokeWidth={5} strokeLinecap="round" transform="translate(100 0) scale(-1 1)" />
      <Path d="M50 78 C50 66 34 66 30 74 M50 78 C50 66 66 66 70 74" stroke={color} strokeWidth={5} strokeLinecap="round" />
    </Svg>
  );
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', alignItems: 'center', gap: 10 },
  word: { fontSize: 19, letterSpacing: 1.2 },
});
