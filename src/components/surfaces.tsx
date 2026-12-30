import type { ReactNode } from 'react';
import { Pressable, StyleSheet, View, type StyleProp, type ViewStyle } from 'react-native';

import { radius, space, TOUCH, useColors } from '@/theme';

import { AppText } from './app-text';
import { Button } from './buttons';
import { ChevronRight, type IconType } from './icons';

export function Card({ children, style }: { children: ReactNode; style?: StyleProp<ViewStyle> }) {
  const colors = useColors();
  return (
    <View style={[styles.card, { backgroundColor: colors.card, borderColor: colors.border }, style]}>
      {children}
    </View>
  );
}

interface SectionHeaderProps {
  title: string;
  hint?: string;
  action?: { title: string; onPress: () => void };
}

export function SectionHeader({ title, hint, action }: SectionHeaderProps) {
  const colors = useColors();
  return (
    <View style={styles.sectionHeader}>
      <View style={styles.flex}>
        <AppText variant="heading" accessibilityRole="header">
          {title}
        </AppText>
        {hint ? (
          <AppText variant="small" secondary>
            {hint}
          </AppText>
        ) : null}
      </View>
      {action ? (
        <Pressable
          accessibilityRole="button"
          accessibilityLabel={`${title}: ${action.title}`}
          hitSlop={12}
          onPress={action.onPress}
          style={styles.action}
        >
          <AppText variant="smallStrong" color={colors.accentText}>
            {action.title}
          </AppText>
          <ChevronRight size={16} color={colors.accentText} />
        </Pressable>
      ) : null}
    </View>
  );
}

export function Divider() {
  const colors = useColors();
  return <View style={{ height: StyleSheet.hairlineWidth, backgroundColor: colors.border }} />;
}

interface EmptyStateProps {
  icon: IconType;
  title: string;
  text: string;
  action?: { title: string; onPress: () => void };
  secondaryAction?: { title: string; onPress: () => void };
}

export function EmptyState({ icon: Icon, title, text, action, secondaryAction }: EmptyStateProps) {
  const colors = useColors();
  return (
    <View style={styles.empty}>
      <View style={[styles.emptyIcon, { backgroundColor: colors.accentSoft }]}>
        <Icon size={28} color={colors.accentText} />
      </View>
      <AppText variant="heading" center>
        {title}
      </AppText>
      <AppText secondary center style={styles.emptyText}>
        {text}
      </AppText>
      {action ? <Button title={action.title} onPress={action.onPress} style={styles.emptyButton} /> : null}
      {secondaryAction ? (
        <Button
          kind="secondary"
          title={secondaryAction.title}
          onPress={secondaryAction.onPress}
          style={styles.emptyButton}
        />
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  card: { borderRadius: radius.lg, borderWidth: 1, padding: space.lg },
  sectionHeader: { flexDirection: 'row', alignItems: 'center', gap: space.md, marginBottom: space.md },
  action: { flexDirection: 'row', alignItems: 'center', gap: 2 },
  empty: { alignItems: 'center', paddingVertical: space.xxl, paddingHorizontal: space.lg },
  emptyIcon: {
    width: TOUCH + 20,
    height: TOUCH + 20,
    borderRadius: radius.lg,
    alignItems: 'center',
    justifyContent: 'center',
    marginBottom: space.lg,
  },
  emptyText: { marginTop: space.xs, maxWidth: 320 },
  emptyButton: { marginTop: space.md, alignSelf: 'stretch' },
});
