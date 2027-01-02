import { router } from 'expo-router';
import { useEffect, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, View } from 'react-native';

import { authService, restoreAccount, useAccount } from '@/auth/account';
import { AuthError } from '@/auth/auth-service';
import { normalizeContact, type Contact, type ContactKind } from '@/auth/contact';
import { isStrongPassword } from '@/auth/password';
import { AppText } from '@/components/app-text';
import { Button } from '@/components/buttons';
import { ConfirmDialog } from '@/components/dialogs';
import { Check } from '@/components/icons';
import { Field, FieldError, PasswordField, Segmented } from '@/components/inputs';
import { ScreenFrame, ScreenHeader } from '@/components/screen';
import { Card } from '@/components/surfaces';
import { useStrings, type Dictionary } from '@/i18n';
import { showToast } from '@/state/toast';
import { radius, space, useColors } from '@/theme';

const CODE_LENGTH = 6;

type Mode = 'login' | 'register' | 'forgot';
type Step =
  | { name: 'form' }
  | { name: 'code'; contact: Contact; registrationId: string }
  | { name: 'linkSent'; contact: Contact };

function messageOf(s: Dictionary, error: unknown): string {
  return s.account.errors[error instanceof AuthError ? error.code : 'unknown'];
}

export default function AccountScreen() {
  const s = useStrings();
  const contact = useAccount((state) => state.contact);
  const [step, setStep] = useState<Step>({ name: 'form' });

  // При запуске могло не быть связи — пробуем ещё раз.
  useEffect(() => {
    if (!useAccount.getState().contact) void restoreAccount();
  }, []);

  const restart = () => setStep({ name: 'form' });
  return (
    <ScreenFrame>
      <ScreenHeader title={s.account.title} />
      <ScrollView contentContainerStyle={styles.content} keyboardShouldPersistTaps="handled">
        {contact ? (
          <SignedIn contact={contact} onLeft={restart} />
        ) : step.name === 'code' ? (
          <CodeForm contact={step.contact} registrationId={step.registrationId} onRestart={restart} />
        ) : step.name === 'linkSent' ? (
          <>
            <AppText>{s.account.linkSent(step.contact.value)}</AppText>
            <Button kind="secondary" title={s.account.toLogin} onPress={restart} />
          </>
        ) : (
          <ContactForm onStep={setStep} />
        )}
      </ScrollView>
    </ScreenFrame>
  );
}

function ContactForm({ onStep }: { onStep: (step: Step) => void }) {
  const s = useStrings();
  const colors = useColors();
  const [mode, setMode] = useState<Mode>('login');
  const [kind, setKind] = useState<ContactKind>('email');
  // Без сервера показываем оба способа, чтобы экран можно было посмотреть целиком.
  const [channels, setChannels] = useState<ContactKind[]>(authService ? ['email'] : ['email', 'phone']);
  const [input, setInput] = useState('');
  const [password, setPassword] = useState('');
  // Согласие должно быть действием человека, поэтому заранее отметка не стоит.
  const [consent, setConsent] = useState(false);
  const [error, setError] = useState<string>();
  const [busy, setBusy] = useState(false);

  useEffect(() => {
    authService?.channels().then(
      (available) => {
        setChannels(available);
        setKind((current) => (available.includes(current) ? current : (available[0] ?? current)));
      },
      (cause) => console.warn('Не удалось узнать способы входа', cause),
    );
  }, []);

  const change = (next: Mode) => {
    setMode(next);
    setPassword('');
    setError(undefined);
  };

  const submit = async () => {
    const contact = normalizeContact(kind, input);
    if (!contact) return setError(s.account.errors[kind]);
    if (mode === 'login' && !password) return setError(s.account.errors.passwordEmpty);
    if (mode === 'register' && !isStrongPassword(password, contact.value)) return setError(s.account.errors.password);
    if (mode === 'register' && !consent) return setError(s.account.errors.consent);
    setError(undefined);
    if (!authService) return showToast(s.account.notConfigured, 'warning');
    setBusy(true);
    try {
      if (mode === 'login') {
        const signedIn = await authService.login(contact, password);
        showToast(s.account.signedIn);
        useAccount.setState({ contact: signedIn });
      } else if (mode === 'register') {
        onStep({ name: 'code', contact, registrationId: await authService.register(contact, password) });
      } else {
        await authService.forgot(contact);
        onStep({ name: 'linkSent', contact });
      }
    } catch (cause) {
      setError(messageOf(s, cause));
      setBusy(false);
    }
  };

  return (
    <>
      {authService ? null : (
        <View style={[styles.notice, { backgroundColor: colors.warningSoft }]}>
          <AppText variant="smallStrong" color={colors.onWarningSoft}>
            {s.account.notConfigured}
          </AppText>
        </View>
      )}
      <AppText secondary>{mode === 'forgot' ? s.account.forgotIntro : s.account.optional}</AppText>
      {mode === 'forgot' ? null : (
        <Segmented
          value={mode}
          onChange={change}
          options={[
            { value: 'login', label: s.account.login },
            { value: 'register', label: s.account.register },
          ]}
        />
      )}
      {channels.length > 1 ? (
        <Segmented
          value={kind}
          onChange={(next) => {
            setKind(next);
            setInput('');
            setError(undefined);
          }}
          options={[
            { value: 'email', label: s.account.email },
            { value: 'phone', label: s.account.phone },
          ]}
        />
      ) : null}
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
      {mode === 'forgot' ? null : (
        <PasswordField
          label={s.account.password}
          hint={mode === 'register' ? s.account.passwordHint : undefined}
          isNew={mode === 'register'}
          value={password}
          onChangeText={setPassword}
          onSubmitEditing={() => void submit()}
        />
      )}
      {mode === 'register' ? (
        <>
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
        </>
      ) : null}
      {error ? <FieldError>{error}</FieldError> : null}
      <Button title={s.account.submit[mode]} loading={busy} onPress={() => void submit()} />
      {mode === 'login' ? (
        <Button kind="secondary" title={s.account.forgot} onPress={() => change('forgot')} />
      ) : mode === 'forgot' ? (
        <Button kind="secondary" title={s.account.toLogin} onPress={() => change('login')} />
      ) : null}
    </>
  );
}

interface CodeFormProps {
  contact: Contact;
  registrationId: string;
  onRestart: () => void;
}

function CodeForm({ contact, registrationId, onRestart }: CodeFormProps) {
  const s = useStrings();
  const [code, setCode] = useState('');
  const [error, setError] = useState<string>();
  const [busy, setBusy] = useState(false);

  const confirm = async () => {
    if (!authService) return;
    if (code.length !== CODE_LENGTH) return setError(s.account.errors.code);
    setBusy(true);
    setError(undefined);
    try {
      const signedIn = await authService.confirm(registrationId, code);
      showToast(s.account.signedIn);
      useAccount.setState({ contact: signedIn });
    } catch (cause) {
      setError(messageOf(s, cause));
      setBusy(false);
    }
  };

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
        onSubmitEditing={() => void confirm()}
      />
      {error ? <FieldError>{error}</FieldError> : null}
      <Button title={s.account.confirm} loading={busy} onPress={() => void confirm()} />
      <AppText variant="small" secondary center>
        {s.account.noCode}
      </AppText>
      <Button kind="secondary" title={s.account.restart} onPress={onRestart} />
    </>
  );
}

function SignedIn({ contact, onLeft }: { contact: Contact; onLeft: () => void }) {
  const s = useStrings();
  const [deleting, setDeleting] = useState(false);

  const run = async (action: Promise<void> | undefined, message: string) => {
    try {
      await action;
      showToast(message);
      onLeft();
      useAccount.setState({ contact: null });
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
      <Button kind="secondary" title={s.account.signOut} onPress={() => void run(authService?.signOut(), s.account.signedOut)} />
      <Button kind="danger" title={s.account.delete} onPress={() => setDeleting(true)} />
      <ConfirmDialog
        visible={deleting}
        title={s.account.deleteTitle}
        text={s.account.deleteText}
        confirmTitle={s.account.delete}
        onConfirm={async () => {
          await run(authService?.deleteAccount(), s.account.deleted);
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
