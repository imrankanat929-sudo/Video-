#!/usr/bin/env bash
# Устанавливает или обновляет ESEP на чистом сервере Ubuntu 24.04 или Debian 12+. Запускать от root.
set -euo pipefail

REPO=https://github.com/imrankanat929-sudo/Video-.git
BRANCH=claude/intelligent-clarke-iulnh3
DIR=/opt/esep
ENV_FILE=$DIR/deploy/.env

[[ $EUID -eq 0 ]] || { echo "Запустите от имени root."; exit 1; }
export DEBIAN_FRONTEND=noninteractive
echo "== Обновления и защита сервера"
apt-get update -q
apt-get upgrade -yq
apt-get install -yq ca-certificates curl git ufw fail2ban unattended-upgrades python3-systemd

# Порт SSH берём из настроек: закрыв его, можно потерять доступ к серверу.
mkdir -p /run/sshd
ssh_ports=$(sshd -T | awk '$1 == "port" { print $2 }')
[[ -n $ssh_ports ]] || { echo "Не удалось узнать порт SSH, файрвол не включаю."; exit 1; }
# Порт текущего подключения добавляем отдельно: он мог быть задан не в настройках sshd.
for port in $ssh_ports $(awk '{ print $4 }' <<< "${SSH_CONNECTION-}"); do ufw allow "$port/tcp"; done
ufw allow 80/tcp
ufw allow 443
ufw default deny incoming
ufw --force enable

cat > /etc/fail2ban/jail.d/esep.local <<'CONF'
[sshd]
enabled = true
backend = systemd
maxretry = 5
bantime = 1h
CONF
systemctl enable fail2ban
systemctl restart fail2ban

cat > /etc/apt/apt.conf.d/20auto-upgrades <<'CONF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
CONF

# Для сборки сайта нужно около 2 ГБ памяти.
if [[ $(free -m | awk '/^Mem:/ { print $2 }') -lt 3000 && ! -e /swapfile ]]; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

command -v docker > /dev/null || curl -fsSL https://get.docker.com | sh

echo "== Код приложения"
if [[ -d $DIR/.git ]]; then
  git -C "$DIR" fetch --depth 1 origin "$BRANCH"
  git -C "$DIR" reset --hard FETCH_HEAD
else
  git clone --depth 1 --single-branch -b "$BRANCH" "$REPO" "$DIR"
fi

if [[ ! -f $ENV_FILE ]]; then
  echo "== Настройки. Они останутся только на этом сервере."
  read -rp "Домен без https (например esep.kz): " domain
  read -rp "SMTP-сервер почты: " smtp_host
  read -rp "Порт SMTP [465]: " smtp_port
  read -rp "Логин SMTP: " smtp_user
  read -rsp "Пароль SMTP (не отображается): " smtp_password; echo
  read -rp "Адрес отправителя [$smtp_user]: " smtp_from
  read -rsp "Ключ Mobizon для SMS (Enter, если его нет): " mobizon; echo
  # Одинарные кавычки: символ $ в пароле останется символом. Саму кавычку экранируем.
  quote() { printf "'%s'" "${1//\'/\\\'}"; }
  (
    umask 077
    {
      echo "SITE_DOMAIN=$(quote "$domain")"
      echo "SMTP_HOST=$(quote "$smtp_host")"
      echo "SMTP_PORT=$(quote "${smtp_port:-465}")"
      echo "SMTP_USER=$(quote "$smtp_user")"
      echo "SMTP_PASSWORD=$(quote "$smtp_password")"
      echo "SMTP_FROM=$(quote "${smtp_from:-$smtp_user}")"
      echo "MOBIZON_API_KEY=$(quote "$mobizon")"
    } > "$ENV_FILE"
  )
fi
chmod 600 "$ENV_FILE"

echo "== Сборка и запуск, это займёт несколько минут"
cd "$DIR/deploy"
docker compose up -d --build --remove-orphans --wait
docker image prune -f > /dev/null

cat <<'DONE'

Готово. Откройте свой домен в браузере и зарегистрируйтесь, затем сделайте себя администратором:

  cd /opt/esep/deploy && docker compose exec api node server/src/cli.ts make-admin ВАША_ПОЧТА

Админка: https://ВАШ_ДОМЕН/admin
Чтобы обновить ESEP, запустите этот скрипт ещё раз.
DONE
