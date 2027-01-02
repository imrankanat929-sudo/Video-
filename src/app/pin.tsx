import { useLocalSearchParams } from 'expo-router';
import { useState } from 'react';
import { ScrollView, StyleSheet } from 'react-native';

import { PinPad } from '@/components/pin-pad';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { goBack } from '@/hooks/navigation';
import { useStrings } from '@/i18n';
import { PIN_LENGTH } from '@/security/create-lock-store';
import { lockStore, useLock } from '@/security/lock';
import { usePinCheck } from '@/security/use-pin-check';
import { showToast } from '@/state/toast';
import { space } from '@/theme';

/** Установка, смена (`?action=change`) и отключение (`?action=off`) кода. */
export default function PinScreen() {
  const s = useStrings();
  const { action } = useLocalSearchParams<{ action?: string }>();
  const [hadPin] = useState(() => lockStore.getState().status !== 'off');
  // Действующий код спрашиваем всегда, даже если экран открыли по прямой ссылке.
  const [confirmed, setConfirmed] = useState(!hadPin);

  const afterCheck = async () => {
    if (action !== 'off') {
      setConfirmed(true);
      return;
    }
    try {
      await lockStore.getState().disable();
      showToast(s.security.disabled);
      goBack();
    } catch {
      showToast(s.common.saveFailed, 'error');
    }
  };

  return (
    <ScreenFrame>
      <ScreenHeader modal title={s.security.lock} />
      <ScrollView contentContainerStyle={styles.content}>
        {confirmed ? <NewPin changing={hadPin} /> : <CurrentPin onSuccess={() => void afterCheck()} />}
      </ScrollView>
    </ScreenFrame>
  );
}

function CurrentPin({ onSuccess }: { onSuccess: () => void }) {
  const s = useStrings();
  return <PinPad title={s.pin.enterCurrent} {...usePinCheck(onSuccess)} />;
}

function NewPin({ changing }: { changing: boolean }) {
  const s = useStrings();
  const status = useLock((state) => state.status);
  const [first, setFirst] = useState<string | null>(null);
  const [value, setValue] = useState('');
  const [error, setError] = useState<string>();

  const change = async (next: string) => {
    setError(undefined);
    setValue(next);
    if (next.length < PIN_LENGTH) return;
    if (first === null) {
      setFirst(next);
      setValue('');
      return;
    }
    if (first !== next) {
      setFirst(null);
      setValue('');
      setError(s.pin.mismatch);
      return;
    }
    try {
      await lockStore.getState().setPin(next);
      showToast(changing ? s.security.changed : s.security.enabled);
      goBack();
    } catch (cause) {
      console.error(cause);
      setFirst(null);
      setValue('');
      setError(s.common.saveFailed);
    }
  };

  return (
    <PinPad
      title={first === null ? s.pin.create : s.pin.repeat}
      hint={first === null ? s.pin.createHint : undefined}
      error={error}
      value={value}
      disabled={status === 'loading'}
      onChange={(next) => void change(next)}
    />
  );
}

const styles = StyleSheet.create({
  content: { flexGrow: 1, justifyContent: 'center', paddingVertical: space.xl },
});
