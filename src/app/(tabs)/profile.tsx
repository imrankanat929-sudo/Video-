import Constants from 'expo-constants';
import { router } from 'expo-router';
import { useState } from 'react';
import { Pressable, StyleSheet, View } from 'react-native';

import { useAccount } from '@/auth/account';
import { AppText } from '@/components/app-text';
import { Avatar } from '@/components/avatar';
import { Button } from '@/components/buttons';
import { ChoiceDialog } from '@/components/choice-dialog';
import { CurrencyDialog } from '@/components/currency-dialog';
import { ConfirmDialog, Dialog } from '@/components/dialogs';
import {
  CircleUser, Coins, FileText, FlaskConical, Languages, Pencil, ReceiptText, ShieldCheck, Trash,
} from '@/components/icons';
import { Field, Segmented } from '@/components/inputs';
import { ActionRow, SwitchRow } from '@/components/rows';
import { TabScreen } from '@/components/screen';
import { Card, Divider, SectionHeader } from '@/components/surfaces';
import type { ThemePreference } from '@/data/settings-repository';
import { CURRENCY_SYMBOLS } from '@/domain/currencies';
import { dictionaries, LANGUAGES, useStrings } from '@/i18n';
import { lockStore, useLock } from '@/security/lock';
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
  const contact = useAccount((state) => state.contact);
  const protectedByPin = useLock((state) => state.status === 'unlocked');
  const [choosing, setChoosing] = useState<'language' | 'currency' | null>(null);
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
      await lockStore.getState().disable();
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
        <ActionRow
          chevron
          icon={CircleUser}
          title={contact ? contact.value : s.profile.signIn}
          hint={contact ? s.profile.account : s.profile.signInHint}
          onPress={() => router.push('/account')}
        />
        <Divider />
        <ActionRow
          chevron
          icon={ShieldCheck}
          title={s.profile.security}
          hint={protectedByPin ? s.profile.securityOn : s.profile.securityOff}
          onPress={() => router.push('/security')}
        />
      </Card>

      <Card>
        <SectionHeader title={s.profile.appearance} />
        <Segmented
          value={settings.theme}
          onChange={(theme) => void attempt(actions.updateSettings({ theme }))}
          options={THEMES.map((value) => ({ value, label: s.profile.themes[value] }))}
        />
        <View style={styles.gap} />
        <SwitchRow
          title={s.profile.hideAmounts}
          hint={s.profile.hideAmountsHint}
          value={settings.hideAmounts}
          onChange={(hideAmounts) => void attempt(actions.updateSettings({ hideAmounts }))}
        />
      </Card>

      <Card>
        <SectionHeader title={s.profile.region} />
        <ActionRow
          chevron
          icon={Languages}
          title={s.profile.language}
          value={s.languageName}
          onPress={() => setChoosing('language')}
        />
        <Divider />
        <ActionRow
          chevron
          icon={Coins}
          title={s.profile.currency}
          value={`${settings.currency} ${CURRENCY_SYMBOLS[settings.currency]}`}
          onPress={() => setChoosing('currency')}
        />
      </Card>

      <Card>
        <SectionHeader title={s.profile.data} />
        {skipped > 0 ? (
          <AppText variant="smallStrong" color={colors.danger}>
            {s.profile.skipped(skipped)}
          </AppText>
        ) : null}
        <ActionRow chevron icon={ReceiptText} title={s.profile.history} onPress={() => router.push('/history')} />
        <Divider />
        <ActionRow
          icon={FlaskConical}
          title={settings.demoMode ? s.profile.demoOff : s.profile.demoOn}
          hint={s.profile.demoHint}
          onPress={() => void attempt(settings.demoMode ? actions.exitDemo() : actions.enterDemo(s.demoTitles))}
        />
        <Divider />
        <ActionRow icon={Trash} title={s.profile.erase} color={colors.danger} onPress={() => setErasing(true)} />
      </Card>

      <Card>
        <SectionHeader title={s.profile.legal} />
        {(['privacy', 'terms'] as const).map((id, i) => (
          <View key={id}>
            {i > 0 ? <Divider /> : null}
            <ActionRow
              chevron
              icon={FileText}
              title={s.legal[id]}
              onPress={() => router.push({ pathname: '/legal/[id]', params: { id } })}
            />
          </View>
        ))}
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
      <ChoiceDialog
        visible={choosing === 'language'}
        title={s.profile.language}
        value={settings.language}
        options={LANGUAGES.map((value) => ({ value, label: dictionaries[value].languageName }))}
        onSelect={(language) => void attempt(actions.updateSettings({ language }))}
        onClose={() => setChoosing(null)}
      />
      <CurrencyDialog visible={choosing === 'currency'} onClose={() => setChoosing(null)} />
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

const styles = StyleSheet.create({
  flex: { flex: 1 },
  person: { flexDirection: 'row', alignItems: 'center', gap: space.lg },
  gap: { height: space.sm },
  footer: { gap: space.sm, paddingHorizontal: space.lg },
  dialogButton: { marginTop: space.sm },
});
