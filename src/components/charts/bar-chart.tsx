import { useEffect, useState } from 'react';
import { StyleSheet, View, type LayoutChangeEvent } from 'react-native';
import { Gesture, GestureDetector } from 'react-native-gesture-handler';
import Animated, { useAnimatedStyle, useSharedValue, withTiming } from 'react-native-reanimated';

import { radius, space, useColors } from '@/theme';

import { AppText } from '../app-text';
import { niceTicks } from './scale';

export interface BarSeries {
  name: string;
  color: string;
}

export interface BarDatum {
  key: string;
  /** Подпись под столбцом; пустая — если подписывать каждый слишком тесно. */
  label: string;
  /** Заголовок подсказки. */
  title: string;
  /** По одному значению на каждую серию. */
  values: number[];
}

interface BarChartProps {
  data: BarDatum[];
  series: BarSeries[];
  formatValue: (value: number) => string;
  formatTick: (value: number) => string;
  /** Краткий итог графика для программ чтения с экрана. */
  summary: string;
  height?: number;
}

const AXIS_WIDTH = 58;
const TOOLTIP_WIDTH = 176;
const TICK_HEIGHT = 14;
const LABEL_WIDTH = 44;

/** Столбчатый график: касание, перетаскивание или наведение показывает точные значения. */
export function BarChart({ data, series, formatValue, formatTick, summary, height = 168 }: BarChartProps) {
  const colors = useColors();
  const [width, setWidth] = useState(0);
  const [selected, setSelected] = useState<string | null>(null);

  const ticks = niceTicks(Math.max(0, ...data.flatMap((d) => d.values)));
  const max = ticks[ticks.length - 1] || 1;
  const slot = data.length > 0 ? width / data.length : 0;
  const barWidth = Math.max(2, Math.min(24, (slot * 0.7 - 2 * (series.length - 1)) / series.length));

  const keyAt = (x: number) =>
    slot > 0 ? (data[Math.min(data.length - 1, Math.max(0, Math.floor(x / slot)))]?.key ?? null) : null;

  const tap = Gesture.Tap()
    .runOnJS(true)
    .onEnd((e) => {
      const key = keyAt(e.x);
      setSelected((current) => (current === key ? null : key));
    });
  // Горизонтальное движение листает столбцы, вертикальное остаётся прокрутке экрана.
  const pan = Gesture.Pan()
    .runOnJS(true)
    .activeOffsetX([-8, 8])
    .failOffsetY([-12, 12])
    .onUpdate((e) => setSelected(keyAt(e.x)));

  const index = data.findIndex((d) => d.key === selected);
  const active = index >= 0 ? data[index] : undefined;
  const tooltipLeft = Math.min(
    Math.max(0, slot * (index + 0.5) - TOOLTIP_WIDTH / 2),
    Math.max(0, width - TOOLTIP_WIDTH),
  );

  return (
    <View accessible accessibilityRole="image" accessibilityLabel={summary}>
      <View style={styles.row}>
        <View style={{ width: AXIS_WIDTH, height }}>
          {ticks.map((tick) => (
            <AppText
              key={tick}
              variant="tiny"
              secondary
              tabular
              numberOfLines={1}
              maxFontSizeMultiplier={1}
              style={[styles.tick, { bottom: (tick / max) * height - TICK_HEIGHT / 2 }]}
            >
              {formatTick(tick)}
            </AppText>
          ))}
        </View>
        <GestureDetector gesture={Gesture.Race(pan, tap)}>
          <View
            style={[styles.plot, { height }]}
            onLayout={(e: LayoutChangeEvent) => setWidth(e.nativeEvent.layout.width)}
            onPointerMove={(e) => {
              if (e.nativeEvent.pointerType === 'mouse') setSelected(keyAt(e.nativeEvent.offsetX));
            }}
            onPointerLeave={(e) => {
              if (e.nativeEvent.pointerType === 'mouse') setSelected(null);
            }}
          >
            {/* Слои не ловят касания, чтобы координаты всегда отсчитывались от области графика. */}
            <View style={styles.layer}>
              {ticks.map((tick) => (
                <View
                  key={tick}
                  style={[styles.grid, { bottom: (tick / max) * height, backgroundColor: colors.chartGrid }]}
                />
              ))}
            </View>
            <View style={[styles.layer, styles.bars]}>
              {width > 0
                ? data.map((datum) => (
                    <View
                      key={datum.key}
                      style={[styles.slot, { opacity: active && datum.key !== selected ? 0.35 : 1 }]}
                    >
                      {series.map((item, i) => (
                        <Bar
                          key={item.name}
                          height={((datum.values[i] ?? 0) / max) * height}
                          width={barWidth}
                          color={item.color}
                        />
                      ))}
                    </View>
                  ))
                : null}
            </View>
            {active ? (
              <View
                style={[
                  styles.tooltip,
                  { left: tooltipLeft, backgroundColor: colors.card, borderColor: colors.border },
                ]}
              >
                <AppText variant="tiny" secondary>
                  {active.title}
                </AppText>
                {series.map((item, i) => (
                  <View key={item.name} style={styles.tooltipRow}>
                    <View style={[styles.key, { backgroundColor: item.color }]} />
                    <AppText variant="smallStrong" numberOfLines={1} style={styles.tooltipValue}>
                      {formatValue(active.values[i] ?? 0)}
                    </AppText>
                  </View>
                ))}
              </View>
            ) : null}
          </View>
        </GestureDetector>
      </View>
      <View style={[styles.labels, { marginLeft: AXIS_WIDTH }]}>
        {data.map((datum) => (
          <View key={datum.key} style={styles.labelSlot}>
            {datum.label ? (
              <AppText
                variant="tiny"
                secondary={datum.key !== selected}
                center
                numberOfLines={1}
                maxFontSizeMultiplier={1}
                style={styles.label}
              >
                {datum.label}
              </AppText>
            ) : null}
          </View>
        ))}
      </View>
      {series.length > 1 ? (
        <View style={styles.legend}>
          {series.map((item) => (
            <View key={item.name} style={styles.legendItem}>
              <View style={[styles.key, { backgroundColor: item.color }]} />
              <AppText variant="small" secondary>
                {item.name}
              </AppText>
            </View>
          ))}
        </View>
      ) : null}
    </View>
  );
}

function Bar({ height, width, color }: { height: number; width: number; color: string }) {
  const animated = useSharedValue(0);
  // Маленькая, но ненулевая сумма должна оставаться видимой.
  const target = height > 0 ? Math.max(2, height) : 0;
  useEffect(() => {
    animated.set(withTiming(target, { duration: 450 }));
  }, [animated, target]);
  const style = useAnimatedStyle(() => ({ height: animated.get() }));
  return <Animated.View style={[styles.bar, { width, backgroundColor: color }, style]} />;
}

const styles = StyleSheet.create({
  row: { flexDirection: 'row', paddingTop: TICK_HEIGHT / 2 },
  plot: { flex: 1, cursor: 'pointer' },
  tick: { position: 'absolute', left: 0, height: TICK_HEIGHT },
  layer: { ...StyleSheet.absoluteFill, pointerEvents: 'none' },
  grid: { position: 'absolute', left: 0, right: 0, height: StyleSheet.hairlineWidth },
  bars: { flexDirection: 'row', alignItems: 'flex-end' },
  slot: { flex: 1, height: '100%', flexDirection: 'row', alignItems: 'flex-end', justifyContent: 'center', gap: 2 },
  bar: { borderTopLeftRadius: 4, borderTopRightRadius: 4 },
  labels: { flexDirection: 'row', marginTop: 6, height: 16 },
  labelSlot: { flex: 1, flexBasis: 0, minWidth: 0, flexDirection: 'row', justifyContent: 'center' },
  // Подпись может быть шире своего столбца, соседние при этом пустые.
  label: { width: LABEL_WIDTH, maxWidth: LABEL_WIDTH, flexShrink: 0, marginHorizontal: -LABEL_WIDTH / 2 },
  legend: { flexDirection: 'row', flexWrap: 'wrap', gap: space.lg, marginTop: space.md },
  legendItem: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  key: { width: 10, height: 10, borderRadius: 3 },
  tooltip: {
    position: 'absolute',
    top: 0,
    width: TOOLTIP_WIDTH,
    borderWidth: 1,
    borderRadius: radius.sm,
    paddingHorizontal: 10,
    paddingVertical: 7,
    gap: 2,
    boxShadow: '0 6px 18px rgba(4, 24, 16, 0.16)',
    pointerEvents: 'none',
  },
  tooltipRow: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  tooltipValue: { flex: 1 },
});
