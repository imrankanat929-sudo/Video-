import { useEffect } from 'react';
import { StyleSheet, View } from 'react-native';
import Animated, { useAnimatedStyle, useSharedValue, withTiming } from 'react-native-reanimated';

import type { BudgetLevel } from '@/domain/budgets';
import { radius, useColors } from '@/theme';

interface ProgressBarProps {
  ratio: number;
  level: BudgetLevel;
  label: string;
}

export function ProgressBar({ ratio, level, label }: ProgressBarProps) {
  const colors = useColors();
  const progress = useSharedValue(0);
  const clamped = Math.min(1, Math.max(0, ratio));
  useEffect(() => {
    progress.set(withTiming(clamped, { duration: 600 }));
  }, [clamped, progress]);
  const fill = useAnimatedStyle(() => ({ width: `${progress.get() * 100}%` }));
  const color = { ok: colors.accent, warning: colors.warning, exceeded: colors.danger }[level];
  return (
    <View
      accessible
      accessibilityRole="progressbar"
      accessibilityLabel={label}
      accessibilityValue={{ min: 0, max: 100, now: Math.round(clamped * 100) }}
      style={[styles.track, { backgroundColor: `${color}2E` }]}
    >
      <Animated.View style={[styles.fill, { backgroundColor: color }, fill]} />
    </View>
  );
}

const styles = StyleSheet.create({
  track: { height: 10, borderRadius: radius.full, overflow: 'hidden' },
  fill: { height: '100%', borderRadius: radius.full },
});
