import { Pressable, StyleSheet, View } from 'react-native';

import { useStrings } from '@/i18n';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';
import { space, useColors } from '@/theme';

import { AppText } from './app-text';

/** Видна на каждом экране, чтобы вымышленные цифры нельзя было принять за свои. */
export function DemoBanner() {
  const demo = useFinance((state) => state.settings.demoMode);
  const colors = useColors();
  const s = useStrings();
  if (!demo) return null;
  const exit = () =>
    financeStore
      .getState()
      .exitDemo()
      .catch(() => showToast(s.common.saveFailed, 'error'));
  return (
    <View style={[styles.banner, { backgroundColor: colors.warningSoft }]}>
      <AppText variant="smallStrong" color={colors.onWarningSoft} style={styles.text}>
        {s.demo.banner}
      </AppText>
      <Pressable accessibilityRole="button" hitSlop={12} onPress={exit}>
        <AppText variant="smallStrong" color={colors.onWarningSoft} style={styles.link}>
          {s.demo.exit}
        </AppText>
      </Pressable>
    </View>
  );
}

const styles = StyleSheet.create({
  banner: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: space.md,
    paddingHorizontal: space.lg,
    paddingVertical: space.sm,
  },
  text: { flex: 1 },
  link: { textDecorationLine: 'underline' },
});
