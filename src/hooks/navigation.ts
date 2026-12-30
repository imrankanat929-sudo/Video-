import { router } from 'expo-router';

/** Экран мог быть открыт по прямой ссылке — тогда возвращаться некуда, и мы уходим на главную. */
export function goBack() {
  if (router.canGoBack()) router.back();
  else router.replace('/');
}
