import { useEffect, useState } from 'react';

import { useStrings } from '@/i18n';

import { PIN_LENGTH } from './create-lock-store';
import { lockStore, useLock } from './lock';

/** Ввод и проверка действующего кода: на экране входа и перед сменой или отключением кода. */
export function usePinCheck(onSuccess: () => void) {
  const s = useStrings();
  const blockedUntil = useLock((state) => state.blockedUntil);
  const [value, setValue] = useState('');
  const [error, setError] = useState<string>();
  const [checking, setChecking] = useState(false);
  const [now, setNow] = useState(() => Date.now());

  useEffect(() => {
    if (blockedUntil <= Date.now()) return;
    const timer = setInterval(() => {
      setNow(Date.now());
      if (Date.now() >= blockedUntil) {
        clearInterval(timer);
        setError(undefined);
      }
    }, 500);
    return () => clearInterval(timer);
  }, [blockedUntil]);

  const secondsLeft = Math.max(0, Math.ceil((blockedUntil - now) / 1000));

  const change = async (next: string) => {
    setError(undefined);
    setValue(next);
    if (next.length < PIN_LENGTH) return;
    setChecking(true);
    try {
      const result = await lockStore.getState().verify(next);
      setNow(Date.now());
      if (result.ok) onSuccess();
      else setError(s.pin.wrong);
    } catch (cause) {
      console.error(cause);
      setError(s.pin.failed);
    }
    setValue('');
    setChecking(false);
  };

  return {
    value,
    disabled: checking || secondsLeft > 0,
    error: secondsLeft > 0 ? s.pin.blocked(secondsLeft) : error,
    onChange: (next: string) => void change(next),
  };
}
