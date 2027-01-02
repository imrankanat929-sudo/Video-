import { router, useFocusEffect } from 'expo-router';
import { useCallback, useState } from 'react';
import { Platform, ScrollView, StyleSheet } from 'react-native';

import { AppText } from '@/components/app-text';
import { ActionRow, SwitchRow } from '@/components/rows';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { Card, Divider } from '@/components/surfaces';
import { useStrings } from '@/i18n';
import { askBiometrics, biometricsReady } from '@/security/biometrics';
import { lockStore, useLock } from '@/security/lock';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';
import { space } from '@/theme';

export default function SecurityScreen() {
  const s = useStrings();
  const locked = useLock((state) => state.status === 'unlocked');
  const biometrics = useLock((state) => state.biometrics);
  const privacyScreen = useFinance((state) => state.settings.privacyScreen);
  const [ready, setReady] = useState(false);
  const native = Platform.OS !== 'web';

  // Человек мог только что настроить Face ID в настройках телефона и вернуться.
  useFocusEffect(
    useCallback(() => {
      biometricsReady().then(setReady, () => setReady(false));
    }, []),
  );

  const fail = () => showToast(s.common.saveFailed, 'error');
  const toggleBiometrics = async (enabled: boolean) => {
    // Убеждаемся, что биометрия действительно работает, прежде чем на неё полагаться.
    if (enabled && !(await askBiometrics(s.pin.biometricPrompt, s.common.cancel))) {
      return showToast(s.security.biometricsFailed, 'error');
    }
    await lockStore.getState().setBiometrics(enabled).catch(fail);
  };

  return (
    <ScreenFrame>
      <ScreenHeader title={s.security.title} />
      <ScrollView contentContainerStyle={styles.content}>
        <Card>
          <SwitchRow
            title={s.security.lock}
            hint={s.security.lockHint}
            value={locked}
            onChange={(on) => router.push(on ? '/pin' : { pathname: '/pin', params: { action: 'off' } })}
          />
          {locked ? (
            <>
              <Divider />
              <ActionRow
                chevron
                title={s.security.change}
                onPress={() => router.push({ pathname: '/pin', params: { action: 'change' } })}
              />
              {native ? (
                <>
                  <Divider />
                  <SwitchRow
                    title={s.security.biometrics}
                    hint={ready ? s.security.biometricsHint : s.security.biometricsMissing}
                    value={biometrics}
                    disabled={!ready && !biometrics}
                    onChange={(on) => void toggleBiometrics(on)}
                  />
                </>
              ) : null}
            </>
          ) : null}
        </Card>
        {native ? (
          <Card>
            <SwitchRow
              title={s.security.privacyScreen}
              hint={Platform.OS === 'android' ? s.security.privacyScreenAndroid : s.security.privacyScreenHint}
              value={privacyScreen}
              onChange={(on) => void financeStore.getState().updateSettings({ privacyScreen: on }).catch(fail)}
            />
          </Card>
        ) : (
          <AppText variant="small" secondary>
            {s.security.webNote}
          </AppText>
        )}
      </ScrollView>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({ content: { padding: space.lg, gap: space.lg } });
