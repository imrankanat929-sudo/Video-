import { router } from 'expo-router';
import type { BottomTabBarProps } from 'expo-router/js-tabs';
import { Fragment } from 'react';
import { Pressable, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { useStrings } from '@/i18n';
import { MAX_CONTENT_WIDTH, radius, space, useColors } from '@/theme';

import { AppText } from './app-text';
import { ChartColumn, House, Plus, User, Wallet, type IconType } from './icons';

type TabName = 'index' | 'analytics' | 'budgets' | 'profile';

const ICONS: Record<TabName, IconType> = {
  index: House,
  analytics: ChartColumn,
  budgets: Wallet,
  profile: User,
};

export function TabBar({ state, emitter, navigateToTab }: BottomTabBarProps) {
  const colors = useColors();
  const s = useStrings();
  const insets = useSafeAreaInsets();
  const labels: Record<TabName, string> = {
    index: s.tabs.home,
    analytics: s.tabs.analytics,
    budgets: s.tabs.budgets,
    profile: s.tabs.profile,
  };

  return (
    <View
      style={[
        styles.bar,
        { backgroundColor: colors.card, borderColor: colors.border, paddingBottom: Math.max(insets.bottom, space.sm) },
      ]}
    >
      <View style={styles.row} accessibilityRole="tablist">
        {state.routes.map((route, i) => {
          const name = route.name as TabName;
          const Icon = ICONS[name];
          const focused = state.index === i;
          const color = focused ? colors.accentText : colors.textSecondary;
          const onPress = () => {
            const event = emitter.emit({ type: 'tabPress', target: route.key, canPreventDefault: true });
            if (!focused && !event.defaultPrevented) navigateToTab(route.key);
          };
          return (
            <Fragment key={route.key}>
              {i === 2 ? (
                <View style={styles.tab}>
                  <Pressable
                    accessibilityRole="button"
                    accessibilityLabel={s.tabs.add}
                    onPress={() => router.push('/transaction/form')}
                    style={({ pressed }) => [
                      styles.add,
                      { backgroundColor: colors.primary, transform: [{ scale: pressed ? 0.94 : 1 }] },
                    ]}
                  >
                    <Plus size={28} color={colors.onPrimary} strokeWidth={2.5} />
                  </Pressable>
                </View>
              ) : null}
              <Pressable
                accessibilityRole="tab"
                accessibilityState={{ selected: focused }}
                accessibilityLabel={labels[name]}
                onPress={onPress}
                style={styles.tab}
              >
                <Icon size={23} color={color} strokeWidth={focused ? 2.4 : 2} />
                <AppText variant="tiny" color={color} numberOfLines={1} maxFontSizeMultiplier={1.15}>
                  {labels[name]}
                </AppText>
              </Pressable>
            </Fragment>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  bar: { borderTopWidth: 1, paddingTop: space.sm },
  row: { flexDirection: 'row', width: '100%', maxWidth: MAX_CONTENT_WIDTH, alignSelf: 'center' },
  tab: { flex: 1, minHeight: 48, alignItems: 'center', justifyContent: 'center', gap: 4 },
  add: { width: 56, height: 48, borderRadius: radius.md + 4, alignItems: 'center', justifyContent: 'center' },
});
