// Управление ролями. Доступно только тому, кто уже вошёл на сам сервер.
import { normalizeContact } from '../../src/auth/contact.ts';
import { createAccounts } from './accounts.ts';
import { openDatabase } from './database.ts';
import { dropPrivileges } from './privileges.ts';

const [command, value = ''] = process.argv.slice(2);
const role = command === 'make-admin' ? 'admin' : command === 'remove-admin' ? 'user' : null;
const contact = normalizeContact(value.includes('@') ? 'email' : 'phone', value);

if (!role || !contact) {
  console.error('Использование: cli.ts make-admin|remove-admin <почта или телефон>');
  process.exit(1);
}

const path = process.env.DATABASE_PATH?.trim() || '/data/esep.db';
dropPrivileges(path);
const db = openDatabase(path);
const accounts = createAccounts({ db, appUrl: '', send: () => {}, now: Date.now });
if (!accounts.setRole(contact.value, role)) {
  console.error(`Аккаунта ${contact.value} нет. Сначала зарегистрируйтесь в приложении.`);
  process.exitCode = 1;
} else {
  console.log(`${contact.value}: роль ${role}. Войдите заново.`);
}
db.close();
