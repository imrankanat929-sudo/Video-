import type { ReactNode } from 'react';
import { ScrollView, StyleSheet, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { goBack } from '@/hooks/navigation';
import { useStrings } from '@/i18n';
import { MAX_CONTENT_WIDTH, space, useColors } from '@/theme';

import { AppText } from './app-text';
import { IconButton } from './buttons';
import { DemoBanner } from './demo-banner';
import { ChevronLeft, X } from './icons';

/** Фон, отступ под системную строку и плашка демо-режима. */
export function ScreenFrame({ children }: { children: ReactNode }) {
  const colors = useColors();
  const insets = useSafeAreaInsets();
  return (
    <View style={[styles.flex, { backgroundColor: colors.background, paddingTop: insets.top }]}>
      <DemoBanner />
      <View style={styles.column}>{children}</View>
    </View>
  );
}

/** Корневой экран вкладки: крупный заголовок и прокрутка. */
export function TabScreen({ title, children }: { title?: string; children: ReactNode }) {
  return (
    <ScreenFrame>
      <ScrollView contentContainerStyle={styles.content} showsVerticalScrollIndicator={false}>
        {title ? (
          <AppText variant="title" accessibilityRole="header">
            {title}
          </AppText>
        ) : null}
        {children}
      </ScrollView>
    </ScreenFrame>
  );
}

interface HeaderProps {
  title: string;
  /** Модальные экраны закрываются крестиком. */
  modal?: boolean;
  right?: ReactNode;
}

export function ScreenHeader({ title, modal = false, right }: HeaderProps) {
  const s = useStrings();
  return (
    <View style={styles.header}>
      <IconButton icon={modal ? X : ChevronLeft} label={modal ? s.common.close : s.common.back} onPress={goBack} />
      <AppText variant="heading" center numberOfLines={1} style={styles.flex} accessibilityRole="header">
        {title}
      </AppText>
      <View style={styles.headerRight}>{right}</View>
    </View>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  column: { flex: 1, width: '100%', maxWidth: MAX_CONTENT_WIDTH, alignSelf: 'center' },
  content: { padding: space.lg, paddingBottom: space.xxl, gap: space.lg },
  header: { flexDirection: 'row', alignItems: 'center', paddingHorizontal: space.sm, paddingVertical: space.xs },
  headerRight: { minWidth: 44, alignItems: 'flex-end' },
});
