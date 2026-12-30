import * as Haptics from 'expo-haptics';
import { Platform } from 'react-native';

export function hapticSuccess() {
  if (Platform.OS === 'web') return;
  // Вибрация — украшение: её отсутствие не должно мешать действию.
  Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success).catch(() => {});
}
