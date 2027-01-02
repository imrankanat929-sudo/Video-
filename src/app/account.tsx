import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, View } from 'react-native';

import { AuthError } from '@/auth/auth-service';
import { authConfigured, authService, restoreAccount, useAccount } from '@/auth/account';
import { normalizeContact, type Contact, type ContactKind } from '@/auth/contact';
import { AppText } from '@/components/app-text';
import { Button } from '@/components/buttons';
import { ConfirmDialog } from '@/components/dialogs';
import { Check } from '@/components/icons';
import { Field, FieldError, Segmented } from '@/components/inputs';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { Card } from '@/components/surfaces';
import { useStrings, type Dictionary } from '@/i18n';
import { showToast } from '@/state/toast';
import { radius, space, useColors } from '@/theme';

const RESEND_SECONDS = 60;
const CODE_LENGTH = 6;

function messageOf(s: Dictionary, error: unknown): string {
  return s.account.errors[error instanceof AuthError ? error.code : 'unknown'];
}

export default function AccountScreen() {
  const s = useStrings();
  const contact = useAccount((state) => state.contact);
  const [sentTo, setSentTo] = useState<Contact | null>(null);

  // При запуске могло не быть связи — пробуем ещё раз.
  useEffect(() => {
    if (!useAccount.getState().contact) void restoreAccount();
  }, []);

  return (
    <ScreenFrame>
      <ScreenHeader title={s.account.title} />
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        {contact ? (
          <SignedIn contact={contact} />
        ) : sentTo ? (
          <CodeForm contact={sentTo} onChangeContact={() => setSentTo(null)} />
        ) : (
          <ContactForm onSent={setSentTo} />
        )}
      </ScrollView>
    </ScreenFrame>
  );
}

function ContactForm({ onSent }: { onSent: (contact: Contact) => void }) {
  const s = useStrings();
  const colors = useColors();
  const [kind, setKind] = useState<ContactKind>('phone');
  const [input, setInput] = useState('');
  // Согласие должно быть действием человека, поэтому заранее отметка не стоит.
  const [consent, setConsent] = useState(false);
  const [error, setError] = useState<string>();
  const [busy, setBusy] = useState(false);

  const send = async () => {
    const contact = normalizeContact(kind, input);
    if (!contact) return setError(s.account.errors[kind]);
    if (!consent) return setError(s.account.errors.consent);
    setError(undefined);
    if (!authConfigured) return showToast(s.account.notConfigured, 'warning');
    setBusy(true);
    try {
      await (await authService()).sendCode(contact);
      onSent(contact);
    } catch (cause) {
      setError(messageOf(s, cause));
      setBusy(false);
    }
  };

  return (
    <>
      {authConfigured ? null : (
        <View style={[styles.notice, { backgroundColor: colors.warningSoft }]}>
          <AppText variant="smallStrong" color={colors.onWarningSoft}>
            {s.account.notConfigured}
          </AppText>
        </View>
      )}
      <AppText secondary>
        {s.account.intro} {s.account.optional}
      </AppText>
      <Segmented
        value={kind}
        onChange={(next) => {
          setKind(next);
          setInput('');
          setError(undefined);
        }}
        options={[
          { value: 'phone', label: s.account.phone },
          { value: 'email', label: s.account.email },
        ]}
      />
      {kind === 'phone' ? (
        <Field
          key="phone"
          label={s.account.phoneLabel}
          placeholder="+7 701 123 45 67"
          value={input}
          onChangeText={setInput}
          inputMode="tel"
          autoComplete="tel"
          textContentType="telephoneNumber"
          maxLength={24}
        />
      ) : (
        <Field
          key="email"
          label={s.account.emailLabel}
          placeholder="name@example.com"
          value={input}
          onChangeText={setInput}
          inputMode="email"
          autoComplete="email"
          textContentType="emailAddress"
          autoCapitalize="none"
          autoCorrect={false}
          maxLength={254}
        />
      )}
      <Pressable
        accessibilityRole="checkbox"
        accessibilityState={{ checked: consent }}
        accessibilityLabel={s.account.consent}
        onPress={() => setConsent(!consent)}
        style={styles.consent}
      >
        <View
          style={[
            styles.checkbox,
            { borderColor: consent ? colors.accent : colors.textSecondary },
            consent && { backgroundColor: colors.accent },
          ]}
        >
          {consent ? <Check size={16} color={colors.onPrimary} strokeWidth={3} /> : null}
        </View>
        <AppText variant="small" style={styles.flex}>
          {s.account.consent}
        </AppText>
      </Pressable>
      <View style={styles.links}>
        {(['privacy', 'terms'] as const).map((id) => (
          <AppText
            key={id}
            variant="smallStrong"
            color={colors.accentText}
            accessibilityRole="link"
            onPress={() => router.push({ pathname: '/legal/[id]', params: { id } })}
          >
            {s.legal[id]}
          </AppText>
        ))}
      </View>
      {error ? <FieldError>{error}</FieldError> : null}
      <Button title={s.account.sendCode} loading={busy} onPress={() => void send()} />
    </>
  );
}

function CodeForm({ contact, onChangeContact }: { contact: Contact; onChangeContact: () => void }) {
  const s = useStrings();
  const [code, setCode] = useState('');
  const [error, setError] = useState<string>();
  const [busy, setBusy] = useState(false);
  const [wait, setWait] = useState(RESEND_SECONDS);

  useEffect(() => {
    if (wait <= 0) return;
    const timer = setTimeout(() => setWait(wait - 1), 1000);
    return () => clearTimeout(timer);
  }, [wait]);

  const attempt = async (action: () => Promise<void>) => {
    setBusy(true);
    setError(undefined);
    try {
      await action();
    } catch (cause) {
      setError(messageOf(s, cause));
    }
    setBusy(false);
  };
  const confirm = () => {
    if (code.length !== CODE_LENGTH) return setError(s.account.errors.code);
    void attempt(async () => {
      const signedIn = await (await authService()).confirmCode(contact, code);
      showToast(s.account.signedIn);
      useAccount.setState({ contact: signedIn });
    });
  };
  const resend = () =>
    void attempt(async () => {
      await (await authService()).sendCode(contact);
      setWait(RESEND_SECONDS);
    });

  return (
    <>
      <AppText>{s.account.codeSent(contact.value)}</AppText>
      <Field
        label={s.account.codeLabel}
        value={code}
        onChangeText={(text) => setCode(text.replace(/\D/g, '').slice(0, CODE_LENGTH))}
        inputMode="numeric"
        autoComplete="one-time-code"
        textContentType="oneTimeCode"
        autoFocus
        onSubmitEditing={confirm}
      />
      {error ? <FieldError>{error}</FieldError> : null}
      <Button title={s.account.confirm} loading={busy} onPress={confirm} />
      {wait > 0 ? (
        <AppText variant="small" secondary center>
          {s.account.resendIn(wait)}
        </AppText>
      ) : (
        <Button kind="secondary" title={s.account.resend} onPress={resend} />
      )}
      <Button kind="secondary" title={s.account.changeContact} onPress={onChangeContact} />
    </>
  );
}

function SignedIn({ contact }: { contact: Contact }) {
  const s = useStrings();
  const [deleting, setDeleting] = useState(false);

  const run = async (action: () => Promise<void>, message: string) => {
    try {
      await action();
      useAccount.setState({ contact: null });
      showToast(message);
    } catch (cause) {
      showToast(messageOf(s, cause), 'error');
    }
  };

  return (
    <>
      <Card>
        <AppText variant="small" secondary>
          {s.account.signedInAs}
        </AppText>
        <AppText variant="heading">{contact.value}</AppText>
      </Card>
      <AppText variant="small" secondary>
        {s.account.syncNote}
      </AppText>
      <Button
        kind="secondary"
        title={s.account.signOut}
        onPress={() => void run(async () => (await authService()).signOut(), s.account.signedOut)}
      />
      <Button kind="danger" title={s.account.delete} onPress={() => setDeleting(true)} />
      <ConfirmDialog
        visible={deleting}
        title={s.account.deleteTitle}
        text={s.account.deleteText}
        confirmTitle={s.account.delete}
        onConfirm={async () => {
          await run(async () => (await authService()).deleteAccount(), s.account.deleted);
          setDeleting(false);
        }}
        onClose={() => setDeleting(false)}
      />
    </>
  );
}

const styles = StyleSheet.create({
  flex: { flex: 1 },
  content: { padding: space.lg, gap: space.lg },
  notice: { borderRadius: radius.md, padding: space.md },
  consent: { flexDirection: 'row', alignItems: 'center', gap: space.md, minHeight: 44 },
  checkbox: {
    width: 24,
    height: 24,
    borderRadius: 7,
    borderWidth: 2,
    alignItems: 'center',
    justifyContent: 'center',
  },
  links: { flexDirection: 'row', flexWrap: 'wrap', columnGap: space.lg, rowGap: space.sm },
});
