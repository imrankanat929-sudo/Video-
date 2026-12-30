import { Pressable, StyleSheet, View } from 'react-native';
import Animated, { FadeInDown, FadeOutDown } from 'react-native-reanimated';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { hideToast, useToastStore } from '@/state/toast';
import { MAX_CONTENT_WIDTH, radius, space, useColors } from '@/theme';

import { AppText } from './app-text';
import { Check, TriangleAlert } from './icons';

/** Сообщения всплывают над панелью вкладок: сверху они закрывали бы кнопку «Назад». */
const TAB_BAR_HEIGHT = 72;

export function ToastHost() {
  const toast = useToastStore((s) => s.toast);
  const colors = useColors();
  const insets = useSafeAreaInsets();
  if (!toast) return null;
  const tint = { success: colors.accent, warning: colors.warning, error: colors.danger }[toast.kind];
  const Icon = toast.kind === 'success' ? Check : TriangleAlert;
  return (
    <View style={[styles.host, { bottom: Math.max(insets.bottom, space.sm) + TAB_BAR_HEIGHT, pointerEvents: 'box-none' }]}>
      <Animated.View key={toast.id} entering={FadeInDown.duration(220)} exiting={FadeOutDown.duration(160)}>
        <Pressable
          accessibilityRole="alert"
          accessibilityLiveRegion="polite"
          onPress={hideToast}
          style={[styles.toast, { backgroundColor: colors.card, borderColor: colors.border }]}
        >
          <Icon size={20} color={tint} />
          <AppText variant="smallStrong" style={styles.text}>
            {toast.message}
          </AppText>
        </Pressable>
      </Animated.View>
    </View>
  );
}

const styles = StyleSheet.create({
  host: { position: 'absolute', left: space.lg, right: space.lg, alignItems: 'center' },
  toast: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: space.md,
    maxWidth: MAX_CONTENT_WIDTH,
    paddingHorizontal: space.lg,
    paddingVertical: space.md,
    borderRadius: radius.md,
    borderWidth: 1,
    boxShadow: '0 8px 24px rgba(4, 24, 16, 0.18)',
  },
  text: { flexShrink: 1 },
});
