import { useEffect, useEffectEvent, useState } from 'react';
import { ScrollView, StyleSheet } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';

import { forgetAccount } from '@/auth/account';
import { useStrings } from '@/i18n';
import { askBiometrics } from '@/security/biometrics';
import { lockStore, useLock } from '@/security/lock';
import { usePinCheck } from '@/security/use-pin-check';
import { financeStore } from '@/state/finance';
import { showToast } from '@/state/toast';
import { space, useColors } from '@/theme';

import { AppText } from './app-text';
import { IconButton } from './buttons';
import { ConfirmDialog } from './dialogs';
import { ScanFace } from './icons';
import { LogoMark } from './logo';
import { PinPad } from './pin-pad';

/** Показывается вместо всех экранов: пока код не введён, записей нет даже «под» ним. */
export function LockScreen() {
  const s = useStrings();
  const colors = useColors();
  const insets = useSafeAreaInsets();
  const biometrics = useLock((state) => state.biometrics);
  const [resetting, setResetting] = useState(false);
  const check = usePinCheck(() => lockStore.getState().unlock());

  const tryBiometrics = async () => {
    if (await askBiometrics(s.pin.biometricPrompt, s.common.cancel)) lockStore.getState().unlock();
  };
  const onOpen = useEffectEvent(() => {
    if (biometrics) void tryBiometrics();
  });
  useEffect(() => onOpen(), []);

  const reset = async () => {
    try {
      // Сначала данные, потом код: сбой посередине не откроет записи.
      await financeStore.getState().eraseEverything();
      await forgetAccount();
      await lockStore.getState().disable();
      showToast(s.profile.erased);
    } catch (error) {
      console.error(error);
      showToast(s.common.deleteFailed, 'error');
    }
    setResetting(false);
  };

  return (
    <ScrollView
      style={{ backgroundColor: colors.background }}
      contentContainerStyle={[styles.content, { paddingTop: insets.top + space.xl, paddingBottom: insets.bottom + space.xl }]}
    >
      <LogoMark size={52} />
      <PinPad
        title={s.pin.enter}
        {...check}
        corner={
          biometrics ? (
            <IconButton icon={ScanFace} label={s.pin.useBiometrics} onPress={() => void tryBiometrics()} />
          ) : undefined
        }
      />
      <AppText
        variant="smallStrong"
        color={colors.accentText}
        accessibilityRole="button"
        onPress={() => setResetting(true)}
        style={styles.forgot}
      >
        {s.pin.forgot}
      </AppText>
      <ConfirmDialog
        visible={resetting}
        title={s.pin.forgotTitle}
        text={s.pin.forgotText}
        confirmTitle={s.pin.forgotConfirm}
        onConfirm={reset}
        onClose={() => setResetting(false)}
      />
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  content: { flexGrow: 1, alignItems: 'center', justifyContent: 'center', gap: space.lg },
  forgot: { padding: space.md },
});
