import { useState, type ReactNode } from 'react';
import { Modal, Pressable, StyleSheet, View } from 'react-native';

import { useStrings } from '@/i18n';
import { MAX_CONTENT_WIDTH, radius, space, useColors } from '@/theme';

import { AppText } from './app-text';
import { Button } from './buttons';
import { CalendarPicker } from './calendar-picker';

interface DialogProps {
  visible: boolean;
  onClose: () => void;
  children: ReactNode;
}

export function Dialog({ visible, onClose, children }: DialogProps) {
  const colors = useColors();
  const s = useStrings();
  return (
    <Modal visible={visible} transparent animationType="fade" onRequestClose={onClose} statusBarTranslucent>
      <View style={styles.center}>
        <Pressable
          accessibilityLabel={s.common.close}
          onPress={onClose}
          style={[StyleSheet.absoluteFill, { backgroundColor: colors.overlay }]}
        />
        <View accessibilityViewIsModal style={[styles.dialog, { backgroundColor: colors.card }]}>
          {children}
        </View>
      </View>
    </Modal>
  );
}

interface ConfirmDialogProps {
  visible: boolean;
  title: string;
  text: string;
  confirmTitle: string;
  /** Диалог остаётся открытым, пока действие не завершится. */
  onConfirm: () => Promise<void>;
  onClose: () => void;
}

export function ConfirmDialog({ visible, title, text, confirmTitle, onConfirm, onClose }: ConfirmDialogProps) {
  const s = useStrings();
  const [busy, setBusy] = useState(false);
  const confirm = () => {
    setBusy(true);
    onConfirm().finally(() => setBusy(false));
  };
  return (
    <Dialog visible={visible} onClose={onClose}>
      <AppText variant="heading">{title}</AppText>
      <AppText secondary style={styles.text}>
        {text}
      </AppText>
      <Button kind="danger" title={confirmTitle} loading={busy} onPress={confirm} />
      <Button kind="secondary" title={s.common.cancel} onPress={onClose} />
    </Dialog>
  );
}

interface DateDialogProps {
  visible: boolean;
  value: string;
  max: string;
  onSelect: (date: string) => void;
  onClose: () => void;
}

export function DateDialog({ visible, value, max, onSelect, onClose }: DateDialogProps) {
  return (
    <Dialog visible={visible} onClose={onClose}>
      <CalendarPicker
        value={value}
        max={max}
        onSelect={(date) => {
          onSelect(date);
          onClose();
        }}
      />
    </Dialog>
  );
}

const styles = StyleSheet.create({
  center: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: space.xl },
  dialog: {
    width: '100%',
    maxWidth: Math.min(420, MAX_CONTENT_WIDTH),
    borderRadius: radius.xl,
    padding: space.xl,
    gap: space.sm,
  },
  text: { marginBottom: space.md },
});
