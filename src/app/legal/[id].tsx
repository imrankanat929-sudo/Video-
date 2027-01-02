import { useLocalSearchParams } from 'expo-router';
import { ScrollView, StyleSheet, View } from 'react-native';

import { AppText } from '@/components/app-text';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { useStrings } from '@/i18n';
import { LEGAL_DOCUMENTS } from '@/legal/documents';
import { radius, space, useColors } from '@/theme';

export default function LegalScreen() {
  const s = useStrings();
  const colors = useColors();
  const { id } = useLocalSearchParams<{ id: string }>();
  const key = id === 'terms' ? 'terms' : 'privacy';
  const document = LEGAL_DOCUMENTS[key];
  return (
    <ScreenFrame>
      <ScreenHeader title={s.legal[key]} />
      <ScrollView contentContainerStyle={styles.content}>
        <View style={[styles.notice, { backgroundColor: colors.warningSoft }]}>
          <AppText variant="smallStrong" color={colors.onWarningSoft}>
            {[s.legal.draft, s.legal.onlyRussian].filter(Boolean).join(' ')}
          </AppText>
        </View>
        <AppText variant="title">{document.title}</AppText>
        <AppText variant="small" secondary>
          {document.updated}
        </AppText>
        {document.sections.map((section) => (
          <View key={section.heading} style={styles.section}>
            <AppText variant="heading" accessibilityRole="header">
              {section.heading}
            </AppText>
            {section.paragraphs.map((paragraph) => (
              <AppText key={paragraph} selectable>
                {paragraph}
              </AppText>
            ))}
          </View>
        ))}
      </ScrollView>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({
  content: { padding: space.lg, paddingBottom: space.xxl * 2, gap: space.md },
  notice: { borderRadius: radius.md, padding: space.md },
  section: { gap: space.sm, marginTop: space.sm },
});
