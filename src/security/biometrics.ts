import * as LocalAuthentication from 'expo-local-authentication';

/** Есть ли на устройстве датчик и настроены ли лицо или отпечаток. */
export async function biometricsReady(): Promise<boolean> {
  return (await LocalAuthentication.hasHardwareAsync()) && (await LocalAuthentication.isEnrolledAsync());
}

/** Запасной путь — наш собственный код, поэтому пароль телефона системе предлагать не нужно. */
export async function askBiometrics(promptMessage: string, cancelLabel: string): Promise<boolean> {
  try {
    const result = await LocalAuthentication.authenticateAsync({
      promptMessage,
      cancelLabel,
      disableDeviceFallback: true,
      fallbackLabel: '',
    });
    return result.success;
  } catch {
    return false;
  }
}
