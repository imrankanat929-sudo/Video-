import { StyleSheet, View } from 'react-native';

import { fonts, useColors } from '@/theme';

import { AppText } from './app-text';
import { User } from './icons';

/** Инициал имени или нейтральная иконка, если имя не указано. */
export function Avatar({ name, size = 40 }: { name: string; size?: number }) {
  const colors = useColors();
  const initial = Array.from(name.trim())[0]?.toUpperCase();
  return (
    <View
      style={[styles.box, { width: size, height: size, borderRadius: size / 2, backgroundColor: colors.accentSoft }]}
    >
      {initial ? (
        <AppText
          color={colors.accentText}
          maxFontSizeMultiplier={1}
          style={{ fontFamily: fonts.semibold, fontSize: size * 0.42, lineHeight: size * 0.55 }}
        >
          {initial}
        </AppText>
      ) : (
        <User size={size * 0.5} color={colors.accentText} />
      )}
    </View>
  );
}

const styles = StyleSheet.create({ box: { alignItems: 'center', justifyContent: 'center' } });
