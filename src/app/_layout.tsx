import {
  Onest_400Regular,
  Onest_500Medium,
  Onest_600SemiBold,
  Onest_700Bold,
  useFonts,
} from '@expo-google-fonts/onest';
import { DarkTheme, DefaultTheme, Stack, ThemeProvider } from 'expo-router';
import * as SplashScreen from 'expo-splash-screen';
import { StatusBar } from 'expo-status-bar';
import * as SystemUI from 'expo-system-ui';
import { useEffect } from 'react';
import { AppState, View } from 'react-native';
import { GestureHandlerRootView } from 'react-native-gesture-handler';
import { SafeAreaProvider } from 'react-native-safe-area-context';

import { restoreAccount } from '@/auth/account';
import { TriangleAlert } from '@/components/icons';
import { LockScreen } from '@/components/lock-screen';
import { EmptyState } from '@/components/surfaces';
import { ToastHost } from '@/components/toast-host';
import { useStrings } from '@/i18n';
import { lockStore, useLock } from '@/security/lock';
import { usePrivacyScreen } from '@/security/privacy-screen';
import { financeStore, useFinance } from '@/state/finance';
import { useColors, useIsDark } from '@/theme';

SplashScreen.preventAutoHideAsync().catch(() => {});

export default function RootLayout() {
  const [fontsLoaded, fontError] = useFonts({
    Onest_400Regular,
    Onest_500Medium,
    Onest_600SemiBold,
    Onest_700Bold,
  });
  const status = useFinance((s) => s.status);
  const lock = useLock((s) => s.status);
  const privacyScreen = useFinance((s) => s.settings.privacyScreen);
  const colors = useColors();
  const dark = useIsDark();
  const s = useStrings();
  // Без фирменного шрифта приложение остаётся рабочим, поэтому ошибка шрифта не блокирует запуск.
  const ready = (fontsLoaded || fontError !== null) && status !== 'loading' && lock !== 'loading';
  usePrivacyScreen(privacyScreen);

  useEffect(() => {
    void financeStore.getState().init();
    void lockStore.getState().init();
    void restoreAccount();
    const subscription = AppState.addEventListener('change', (state) => {
      if (state === 'background') lockStore.getState().wentToBackground();
      if (state === 'active') lockStore.getState().cameToForeground();
    });
    return () => subscription.remove();
  }, []);

  useEffect(() => {
    if (ready) SplashScreen.hideAsync().catch(() => {});
  }, [ready]);

  useEffect(() => {
    SystemUI.setBackgroundColorAsync(colors.background).catch(() => {});
  }, [colors.background]);

  if (!ready) return null;

  const base = dark ? DarkTheme : DefaultTheme;
  return (
    <GestureHandlerRootView style={{ flex: 1 }}>
      <SafeAreaProvider>
        <ThemeProvider value={{ ...base, colors: { ...base.colors, background: colors.background } }}>
          <StatusBar style={dark ? 'light' : 'dark'} />
          {lock === 'locked' ? (
            <LockScreen />
          ) : status === 'error' ? (
            <View style={{ flex: 1, justifyContent: 'center', backgroundColor: colors.background }}>
              <EmptyState
                icon={TriangleAlert}
                title={s.loadError.title}
                text={s.loadError.text}
                action={{ title: s.common.retry, onPress: () => void financeStore.getState().init() }}
              />
            </View>
          ) : (
            <Stack screenOptions={{ headerShown: false, contentStyle: { backgroundColor: colors.background } }}>
              <Stack.Screen name="(tabs)" />
              <Stack.Screen name="transaction/form" options={{ presentation: 'fullScreenModal' }} />
              <Stack.Screen name="budget/[id]" options={{ presentation: 'fullScreenModal' }} />
              <Stack.Screen name="pin" options={{ presentation: 'fullScreenModal' }} />
            </Stack>
          )}
          <ToastHost />
        </ThemeProvider>
      </SafeAreaProvider>
    </GestureHandlerRootView>
  );
}
