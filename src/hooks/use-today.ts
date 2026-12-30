import { useEffect, useState } from 'react';
import { AppState } from 'react-native';

import { todayIso } from '@/domain/dates';

/** Сегодняшняя дата, которая обновляется в полночь и при возвращении в приложение. */
export function useToday(): string {
  const [today, setToday] = useState(() => todayIso());
  useEffect(() => {
    const refresh = () => setToday(todayIso());
    const timer = setInterval(refresh, 60_000);
    const subscription = AppState.addEventListener('change', refresh);
    return () => {
      clearInterval(timer);
      subscription.remove();
    };
  }, []);
  return today;
}
