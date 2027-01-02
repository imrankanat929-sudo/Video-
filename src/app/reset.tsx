import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Platform, ScrollView, StyleSheet } from 'react-native';

import { authService, useAccount } from '@/auth/account';
import { AuthError } from '@/auth/auth-service';
import { isStrongPassword } from '@/auth/password';
import { AppText } from '@/components/app-text';
import { Button } from '@/components/buttons';
import { FieldError, PasswordField } from '@/components/inputs';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { useStrings } from '@/i18n';
import { showToast } from '@/state/toast';
import { space } from '@/theme';

/** Сюда ведёт одноразовая ссылка из письма: https://сайт/reset#токен. Она открывается в браузере. */
export default function ResetScreen() {
  const s = useStrings();
  const [token] = useState(() => (Platform.OS === 'web' ? window.location.hash.slice(1) : ''));
  const [password, setPassword] = useState('');
  const [error, setError] = useState<string>();
  const [busy, setBusy] = useState(false);

  // Убираем токен из адресной строки и истории браузера.
  useEffect(() => {
    if (Platform.OS === 'web') window.history.replaceState(window.history.state, '', window.location.pathname);
  }, []);

  const save = async () => {
    if (!isStrongPassword(password)) return setError(s.account.errors.password);
    if (!authService) return setError(s.account.notConfigured);
    setBusy(true);
    setError(undefined);
    try {
      await authService.reset(token, password);
      useAccount.setState({ contact: null });
      showToast(s.account.passwordChanged);
      router.replace('/account');
    } catch (cause) {
      setError(s.account.errors[cause instanceof AuthError ? cause.code : 'unknown']);
      setBusy(false);
    }
  };

  return (
    <ScreenFrame>
      <ScreenHeader title={s.account.newPassword} />
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        {token ? (
          <>
            <AppText secondary>{s.account.newPasswordIntro}</AppText>
            <PasswordField
              label={s.account.newPassword}
              hint={s.account.passwordHint}
              isNew
              value={password}
              onChangeText={setPassword}
              onSubmitEditing={() => void save()}
            />
            {error ? <FieldError>{error}</FieldError> : null}
            <Button title={s.common.save} loading={busy} onPress={() => void save()} />
          </>
        ) : (
          <>
            <AppText>{s.account.errors.link}</AppText>
            <Button title={s.account.toLogin} onPress={() => router.replace('/account')} />
          </>
        )}
      </ScrollView>
    </ScreenFrame>
  );
}

const styles = StyleSheet.create({ content: { padding: space.lg, gap: space.lg } });
