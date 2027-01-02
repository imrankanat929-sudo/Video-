export interface Config {
  /** Адрес сайта без завершающей черты, например https://esep.kz */
  appUrl: string;
  databasePath: string;
  port: number;
  host: string;
  smtp: { host: string; port: number; user: string; password: string; from: string } | null;
  mobizonKey: string | null;
  /** Папка со сборкой сайта. */
  webRoot: string | null;
  /** Заголовок с адресом посетителя, который хостинг перезаписывает сам. */
  clientIpHeader: string | null;
  /** Сколько SMS в сутки можно отправить всего: защита от накрутки счёта. */
  smsPerDay: number;
}

/** Сервер не запускается с неполными настройками: лучше явная ошибка, чем незаметная дыра. */
export function readConfig(env: NodeJS.ProcessEnv): Config {
  const problems: string[] = [];
  const required = (name: string) => {
    const value = env[name]?.trim();
    if (!value) problems.push(`не задана переменная ${name}`);
    return value ?? '';
  };
  const number = (name: string, fallback: number) => {
    const value = Number(env[name]?.trim() || fallback);
    if (!Number.isInteger(value) || value <= 0) problems.push(`${name} должна быть целым положительным числом`);
    return value;
  };

  // Render сам сообщает адрес сайта. APP_URL нужен, когда подключён свой домен.
  const appUrl = (env.APP_URL?.trim() || required('RENDER_EXTERNAL_URL')).replace(/\/+$/, '');
  if (appUrl && !/^https:\/\/[a-z0-9.-]+$/i.test(appUrl)) {
    problems.push('Адрес сайта (APP_URL) должен начинаться с https:// и содержать только домен');
  }
  const smtp = env.SMTP_HOST?.trim()
    ? {
        host: env.SMTP_HOST.trim(),
        port: number('SMTP_PORT', 465),
        user: required('SMTP_USER'),
        password: required('SMTP_PASSWORD'),
        from: required('SMTP_FROM'),
      }
    : null;
  const mobizonKey = env.MOBIZON_API_KEY?.trim() || null;
  if (!smtp && !mobizonKey) problems.push('нужна почта (SMTP_*) или SMS (MOBIZON_API_KEY), иначе код не отправить');

  const config: Config = {
    appUrl,
    databasePath: env.DATABASE_PATH?.trim() || '/data/esep.db',
    port: number('PORT', 3000),
    host: env.HOST?.trim() || '0.0.0.0',
    smtp,
    mobizonKey,
    webRoot: env.WEB_ROOT?.trim() || null,
    clientIpHeader: env.CLIENT_IP_HEADER?.trim().toLowerCase() || null,
    smsPerDay: number('SMS_PER_DAY', 100),
  };
  if (problems.length > 0) throw new Error(`Ошибки в настройках:\n- ${problems.join('\n- ')}`);
  return config;
}
