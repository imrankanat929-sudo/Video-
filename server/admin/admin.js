// Все данные вставляются через textContent: чужой текст не может стать разметкой или скриптом.
const $ = (id) => document.getElementById(id);
const EVENTS = {
  registered: 'Регистрация', login: 'Вход', login_wrong: 'Неверный пароль', login_blocked: 'Вход заблокированного',
  code_wrong: 'Неверный код', reset_requested: 'Запрос нового пароля', reset_done: 'Пароль изменён',
  reset_invalid: 'Негодная ссылка для пароля', limited: 'Превышен лимит попыток', foreign_origin: 'Запрос с чужого сайта',
  admin_denied: 'Попытка открыть админку', user_blocked: 'Пользователь заблокирован',
  user_unblocked: 'Пользователь разблокирован', account_deleted: 'Аккаунт удалён',
};
const ERRORS = { credentials: 'Неверный логин или пароль', rate: 'Слишком много попыток. Подождите 15 минут.', blocked: 'Аккаунт заблокирован' };

async function api(path, method = 'GET', data) {
  const response = await fetch(path, {
    method,
    ...(data && { headers: { 'content-type': 'application/json' }, body: JSON.stringify(data) }),
  });
  const result = response.status === 204 ? {} : await response.json().catch(() => ({}));
  if (!response.ok) throw Object.assign(new Error(ERRORS[result.error] ?? 'Не получилось. Попробуйте ещё раз.'), { status: response.status });
  return result;
}

const time = (ms) => (ms ? new Date(ms).toLocaleString('ru-RU', { dateStyle: 'short', timeStyle: 'short' }) : '—');
function row(...cells) {
  const tr = document.createElement('tr');
  for (const cell of cells) {
    const td = document.createElement('td');
    td.append(cell);
    tr.append(td);
  }
  return tr;
}
const fail = (error) => { $('message').textContent = error.message; };

let lastEvent = '';
async function loadEvents(more = false) {
  const { events } = await api(`/api/admin/events?all=${$('all').checked ? 1 : 0}&before=${more ? lastEvent : ''}`);
  if (!more) $('events').replaceChildren();
  for (const e of events) $('events').append(row(time(e.at), EVENTS[e.type] ?? e.type, e.contact || '—', e.ip, e.agent || '—'));
  lastEvent = events.at(-1)?.id ?? lastEvent;
  $('more-events').hidden = events.length < 100;
}

async function loadUsers(more = false) {
  const offset = more ? $('users').children.length : 0;
  const { users } = await api(`/api/admin/users?offset=${offset}&search=${encodeURIComponent($('search').value)}`);
  if (!more) $('users').replaceChildren();
  for (const user of users) {
    let access = 'Администратор';
    if (user.role !== 'admin') {
      access = document.createElement('button');
      access.textContent = user.blocked ? 'Разблокировать' : 'Заблокировать';
      access.className = user.blocked ? '' : 'danger';
      access.onclick = () => {
        if (!user.blocked && !confirm(`Заблокировать ${user.contact}? Все устройства выйдут из аккаунта.`)) return;
        api(`/api/admin/users/${user.id}/blocked`, 'POST', { blocked: !user.blocked }).then(show, fail);
      };
    }
    $('users').append(row(user.contact, time(user.createdAt), time(user.lastLoginAt), access));
  }
  $('more-users').hidden = users.length < 50;
}

async function show() {
  try {
    await Promise.all([loadEvents(), loadUsers()]);
    $('message').textContent = '';
  } catch (error) {
    if (error.status !== 404) return fail(error);
    $('login').hidden = false;
    $('panel').hidden = $('logout').hidden = true;
    return;
  }
  $('login').hidden = true;
  $('panel').hidden = $('logout').hidden = false;
}

$('login').onsubmit = async (event) => {
  event.preventDefault();
  const { contact, password } = Object.fromEntries(new FormData(event.target));
  try {
    await api('/api/auth/login', 'POST', { kind: contact.includes('@') ? 'email' : 'phone', contact, password });
    event.target.reset();
    await show();
    // Обычному пользователю сюда нельзя; вход в само приложение при этом остаётся.
    if ($('panel').hidden) $('message').textContent = 'У этого аккаунта нет прав администратора.';
  } catch (error) {
    fail(error);
  }
};
$('logout').onclick = () => api('/api/auth/logout', 'POST').then(show, fail);
$('all').onchange = () => loadEvents().catch(fail);
$('more-events').onclick = () => loadEvents(true).catch(fail);
$('more-users').onclick = () => loadUsers(true).catch(fail);
let typing;
$('search').oninput = () => { clearTimeout(typing); typing = setTimeout(() => loadUsers().catch(fail), 300); };
void show();
