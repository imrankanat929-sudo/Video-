import * as ScreenCapture from 'expo-screen-capture';
import { useEffect } from 'react';
import { Platform } from 'react-native';

/**
 * Прячет содержимое в списке открытых приложений. На iOS система размывает снимок окна,
 * на Android это умеет только FLAG_SECURE, который заодно запрещает скриншоты.
 */
export function usePrivacyScreen(enabled: boolean) {
  useEffect(() => {
    if (!enabled) return;
    const report = (error: unknown) => console.warn('Не удалось изменить защиту экрана', error);
    if (Platform.OS === 'ios') {
      ScreenCapture.enableAppSwitcherProtectionAsync(1).catch(report);
      return () => void ScreenCapture.disableAppSwitcherProtectionAsync().catch(report);
    }
    if (Platform.OS === 'android') {
      ScreenCapture.preventScreenCaptureAsync('privacy').catch(report);
      return () => void ScreenCapture.allowScreenCaptureAsync('privacy').catch(report);
    }
  }, [enabled]);
}
