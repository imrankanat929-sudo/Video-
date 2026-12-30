import { create } from 'zustand';

export type ToastKind = 'success' | 'warning' | 'error';

interface ToastState {
  toast: { id: number; message: string; kind: ToastKind } | null;
}

export const useToastStore = create<ToastState>()(() => ({ toast: null }));

let nextId = 0;
let timer: ReturnType<typeof setTimeout> | undefined;

export function hideToast() {
  clearTimeout(timer);
  useToastStore.setState({ toast: null });
}

export function showToast(message: string, kind: ToastKind = 'success') {
  clearTimeout(timer);
  nextId += 1;
  useToastStore.setState({ toast: { id: nextId, message, kind } });
  timer = setTimeout(hideToast, kind === 'success' ? 2500 : 5000);
}
