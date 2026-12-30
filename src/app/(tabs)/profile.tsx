import Constants from 'expo-constants';
import { router } from 'expo-router';
import { useState, type ReactNode } from 'react';
import { Pressable, StyleSheet, Switch, View } from 'react-native';

import { AppText } from '@/components/app-text';
import { Avatar } from '@/components/avatar';
import { Button } from '@/components/buttons';
import { ConfirmDialog, Dialog } from '@/components/dialogs';
import { ChevronRight, FlaskConical, Pencil, ReceiptText, Trash, type IconType } from '@/components/icons';
import { Field, Segmented } from '@/components/inputs';
import { TabScreen } from '@/components/screen';
import { Card, Divider, SectionHeader } from '@/components/surfaces';
import type { ThemePreference } from '@/data/settings-repository';
import { useStrings } from '@/i18n';
import { financeStore, useFinance } from '@/state/finance';
import { showToast } from '@/state/toast';
import { space, useColors } from '@/theme';

const THEMES: ThemePreference[] = ['system', 'light', 'dark'];
const MAX_NAME_LENGTH = 30;

export default function ProfileScreen() {
  const s = useStrings();
  const colors = useColors();
  const settings = useFinance((state) => state.settings);
  const skipped = useFinance((state) => state.skipped);
  const [editingName, setEditingName] = useState(false);
  const [name, setName] = useState('');
  const [erasing, setErasing] = useState(false);

  const attempt = (action: Promise<void>) => action.catch(() => showToast(s.common.saveFailed, 'error'));
  const actions = financeStore.getState();

  const openNameEditor = () => {
    setName(settings.name);
    setEditingName(true);
  };
  const saveName = () => {
    void attempt(actions.updateSettings({ name: name.trim() }));
    setEditingName(false);
  };
  const erase = async () => {
    try {
      await actions.eraseEverything();
      showToast(s.profile.erased);
    } catch {
      showToast(s.common.deleteFailed, 'error');
    }
    setErasing(false);
  };

  return (
    <TabScreen title={s.profile.title}>
      <Card>
        <Pressable
          accessibilityRole="button"
          accessibilityLabel={s.profile.editName}
          onPress={openNameEditor}
          style={styles.person}
        >
          <Avatar name={settings.name} size={56} />
          <View style={styles.flex}>
            <AppText variant="heading">{settings.name || s.profile.noName}</AppText>
            <AppText variant="small" secondary>
              {s.profile.noNameHint}
            </AppText>
          </View>
          <Pencil size={18} color={colors.textSecondary} />
        </Pressable>
      </Card>

      <Card>
        <SectionHeader title={s.profile.appearance} />
        <Segmented
          value={settings.theme}
          onChange={(theme) => void attempt(actions.updateSettings({ theme }))}
          options={THEMES.map((value) => ({ value, label: s.profile.themes[value] }))}
        />
        <View style={styles.row}>
          <View style={styles.flex}>
            <AppText>{s.profile.hideAmounts}</AppText>
            <AppText variant="small" secondary>
              {s.profile.hideAmountsHint}
            </AppText>
          </View>
          <Switch
            accessibilityLabel={s.profile.hideAmounts}
            value={settings.hideAmounts}
            onValueChange={(hideAmounts) => void attempt(actions.updateSettings({ hideAmounts }))}
            trackColor={{ true: colors.accent, false: colors.border }}
            thumbColor="#FFFFFF"
          />
        </View>
      </Card>

      <Card>
        <SectionHeader title={s.profile.region} />
        <InfoRow label={s.profile.language} value={s.languageName} />
        <Divider />
        <InfoRow label={s.profile.currency} value={s.profile.currencyValue} />
      </Card>

      <Card>
        <SectionHeader title={s.profile.data} />
        {skipped > 0 ? (
          <AppText variant="smallStrong" color={colors.danger}>
            {s.profile.skipped(skipped)}
          </AppText>
        ) : null}
        <ActionRow icon={ReceiptText} title={s.profile.history} onPress={() => router.push('/history')}>
          <ChevronRight size={18} color={colors.textSecondary} />
        </ActionRow>
        <Divider />
        <ActionRow
          icon={FlaskConical}
          title={settings.demoMode ? s.profile.demoOff : s.profile.demoOn}
          hint={s.profile.demoHint}
          onPress={() => void attempt(settings.demoMode ? actions.exitDemo() : actions.enterDemo())}
        />
        <Divider />
        <ActionRow icon={Trash} title={s.profile.erase} color={colors.danger} onPress={() => setErasing(true)} />
      </Card>

      <View style={styles.footer}>
        <AppText variant="small" secondary center>
          {s.profile.privacy}
        </AppText>
        <AppText variant="small" secondary center>
          {s.profile.version(Constants.expoConfig?.version ?? '')} · {s.profile.slogan}
        </AppText>
      </View>

      <Dialog visible={editingName} onClose={() => setEditingName(false)}>
        <Field
          label={s.profile.name}
          placeholder={s.profile.namePlaceholder}
          value={name}
          onChangeText={setName}
          maxLength={MAX_NAME_LENGTH}
          autoFocus
          returnKeyType="done"
          onSubmitEditing={saveName}
        />
        <Button title={s.common.save} onPress={saveName} style={styles.dialogButton} />
      </Dialog>
      <ConfirmDialog
        visible={erasing}
        title={s.profile.eraseTitle}
        text={s.profile.eraseText}
        confirmTitle={s.common.delete}
        onConfirm={erase}
        onClose={() => setErasing(false)}
      />
    </TabScreen>
  );
}

function InfoRow({ label, value }: { label: string; value: string }) {
  return (
    <View style={styles.info}>
      <AppText>{label}</AppText>
      <AppText secondary>{value}</AppText>
    </View>
  );
}

interface ActionRowProps {
  icon: IconType;
  title: string;
  hint?: string;
  color?: string;
  onPress: () => void;
  children?: ReactNode;
}

function ActionRow({ icon: Icon, title, hint, color, onPress, children }: ActionRowProps) {
  const colors = useColors();
  return (
    <Pressable
      accessibilityRole="button"
      onPress={onPress}
      style={({ pressed }) => [styles.action, pressed && { opacity: 0.6 }]}
    >
      <Icon size={20} color={color ?? colors.textSecondary} />
      <View style={styles.flex}>
        <AppText color={color}>{title}</AppText>
        {hint ? (
          <AppText variant="small" secondary>
            {hint}
          </AppText>
        ) : null}
      </View>
      {children}
    </Pressable>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  person: { flexDirection: 'row', alignItems: 'center', gap: space.lg },
  row: { flexDirection: 'row', alignItems: 'center', gap: space.md, paddingTop: space.lg },
  info: { flexDirection: 'row', justifyContent: 'space-between', gap: space.md, paddingVertical: space.md },
  action: { flexDirection: 'row', alignItems: 'center', gap: space.md, minHeight: 52, paddingVertical: space.sm },
  footer: { gap: space.sm, paddingHorizontal: space.lg },
  dialogButton: { marginTop: space.sm },
});
