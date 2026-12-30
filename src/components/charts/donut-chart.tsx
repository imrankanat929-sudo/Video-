import type { ReactNode } from 'react';
import { StyleSheet, View } from 'react-native';
import Svg, { Circle, G } from 'react-native-svg';

export interface DonutSlice {
  key: string;
  value: number;
  color: string;
}

interface DonutChartProps {
  slices: DonutSlice[];
  selected: string | null;
  onSelect: (key: string | null) => void;
  summary: string;
  size?: number;
  children: ReactNode;
}

const STROKE = 22;
const GAP = 3;

/** Кольцевая диаграмма; `children` показываются в центре. */
export function DonutChart({ slices, selected, onSelect, summary, size = 196, children }: DonutChartProps) {
  const r = (size - STROKE) / 2;
  const length = 2 * Math.PI * r;
  const total = slices.reduce((sum, s) => sum + s.value, 0);
  const gap = slices.length > 1 ? GAP : 0;
  const arcs = slices.map((slice, i) => {
    const before = slices.slice(0, i).reduce((sum, s) => sum + s.value, 0);
    return {
      ...slice,
      offset: (before / total) * length,
      // Доли процента остались бы невидимыми после вычитания зазора.
      arc: Math.max(1.5, (slice.value / total) * length - gap),
    };
  });
  return (
    <View style={[styles.box, { width: size, height: size }]}>
      <Svg width={size} height={size} accessible accessibilityLabel={summary}>
        <G rotation={-90} origin={`${size / 2}, ${size / 2}`}>
          {arcs.map((a) => (
            <Circle
              key={a.key}
              cx={size / 2}
              cy={size / 2}
              r={r}
              fill="none"
              stroke={a.color}
              strokeWidth={STROKE}
              strokeDasharray={`${a.arc} ${length - a.arc}`}
              strokeDashoffset={-a.offset}
              opacity={selected && selected !== a.key ? 0.3 : 1}
              onPress={() => onSelect(selected === a.key ? null : a.key)}
            />
          ))}
        </G>
      </Svg>
      <View style={styles.center}>{children}</View>
    </View>
  );
}

const styles = StyleSheet.create({
  box: { alignSelf: 'center' },
  center: {
    ...StyleSheet.absoluteFill,
    alignItems: 'center',
    justifyContent: 'center',
    padding: STROKE + 10,
    pointerEvents: 'none',
  },
});
