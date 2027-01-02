import nodemailer from 'nodemailer';

import type { Contact, ContactKind } from '../../src/auth/contact.ts';
import type { Config } from './config.ts';

export interface Message {
  subject: string;
  text: string;
  /** Короткий текст для SMS. */
  short: string;
}

export interface Messenger {
  channels: ContactKind[];
  send(to: Contact, message: Message): Promise<void>;
}

export function createMessenger(config: Config): Messenger {
  const mail = config.smtp;
  const transport = mail
    ? nodemailer.createTransport({
        host: mail.host,
        port: mail.port,
        secure: mail.port === 465,
        // На порту 587 письмо не уйдёт, если сервер почты не включил шифрование.
        requireTLS: true,
        auth: { user: mail.user, pass: mail.password },
        connectionTimeout: 15_000,
      })
    : null;
  const key = config.mobizonKey;

  return {
    channels: [...(transport ? (['email'] as const) : []), ...(key ? (['phone'] as const) : [])],
    async send(to, message) {
      if (to.kind === 'email') {
        if (!transport || !mail) throw new Error('Почта не настроена');
        await transport.sendMail({ from: mail.from, to: to.value, subject: message.subject, text: message.text });
        return;
      }
      if (!key) throw new Error('SMS не настроены');
      // Формат взят из официального клиента github.com/mobizon/mobizon-php.
      const query = new URLSearchParams({ api: 'v1', output: 'json', apiKey: key });
      const response = await fetch(`https://api.mobizon.kz/service/message/sendsmsmessage?${query}`, {
        method: 'POST',
        body: new URLSearchParams({ recipient: to.value.slice(1), text: message.short }),
        signal: AbortSignal.timeout(15_000),
      });
      const result = (await response.json()) as { code?: number };
      if (result.code !== 0 && result.code !== 100) throw new Error(`Mobizon вернул код ${result.code}`);
    },
  };
}

export const messages = {
  code: (code: string): Message => ({
    subject: `${code} — код для регистрации в ESEP`,
    text: `Ваш код: ${code}\n\nОн действует 15 минут. Никому его не сообщайте.\nЕсли вы не регистрировались в ESEP, просто удалите это письмо.`,
    short: `ESEP: код ${code}. Никому его не сообщайте.`,
  }),
  alreadyRegistered: (appUrl: string): Message => ({
    subject: 'У вас уже есть аккаунт ESEP',
    text: `Кто-то пытался зарегистрироваться в ESEP с этим адресом, но аккаунт уже есть.\n\nЕсли это вы, войдите или восстановите пароль: ${appUrl}/account\nЕсли не вы, ничего делать не нужно.`,
    short: `ESEP: аккаунт с этим номером уже есть. Войдите или восстановите пароль.`,
  }),
  reset: (link: string): Message => ({
    subject: 'Новый пароль для ESEP',
    text: `Чтобы задать новый пароль, откройте ссылку:\n${link}\n\nОна сработает один раз в течение 30 минут.\nЕсли вы не просили сменить пароль, не открывайте её: старый пароль продолжит работать.`,
    short: `ESEP: новый пароль ${link}`,
  }),
  passwordChanged: (): Message => ({
    subject: 'Пароль ESEP изменён',
    text: 'Пароль вашего аккаунта ESEP изменён, все устройства вышли из аккаунта.\n\nЕсли это были не вы, сразу восстановите пароль на экране входа.',
    short: 'ESEP: пароль изменён. Если это не вы, восстановите его на экране входа.',
  }),
};
