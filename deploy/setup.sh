#!/usr/bin/env bash
# Ubuntu 서버에 착한상조를 설치하거나 업데이트합니다. 여러 번 실행해도 됩니다.
# 사용법: sudo bash deploy/setup.sh [도메인]
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP=/opt/chakhan-sangjo
ENV_FILE=/etc/chakhan-sangjo.env
DOMAIN_FILE=/etc/chakhan-sangjo.domain
DOMAIN="${1:-}"

die() { echo "오류: $*" >&2; exit 1; }
[[ $EUID -eq 0 ]] || die "sudo로 실행해 주세요."
. /etc/os-release
[[ "$ID" == ubuntu ]] || die "Ubuntu 서버에서만 실행할 수 있습니다."

# 한 번 연결한 도메인은 기억해서, 업데이트할 때 빠뜨려도 미리보기로 돌아가지 않습니다.
if [[ -z "$DOMAIN" && -f "$DOMAIN_FILE" ]]; then DOMAIN="$(cat "$DOMAIN_FILE")"; fi
if [[ -n "$DOMAIN" && ! "$DOMAIN" =~ ^([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z0-9-]{2,}$ ]]; then
  die "도메인 형식이 올바르지 않습니다: $DOMAIN"
fi

echo "== 기본 설정"
timedatectl set-timezone Asia/Seoul
if [[ -z "$(swapon --show)" && ! -e /swapfile ]]; then
  fallocate -l 1G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile >/dev/null
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

echo "== 프로그램 설치 (몇 분 걸립니다)"
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
apt-get -o DPkg::Lock::Timeout=300 -qq update
apt-get -o DPkg::Lock::Timeout=300 -qq install -y mysql-server python3-venv caddy curl openssl >/dev/null
systemctl restart mysql

echo "== 데이터베이스"
if [[ ! -f "$ENV_FILE" ]]; then
  ( umask 077
    cat > "$ENV_FILE" <<EOF
DB_HOST=127.0.0.1
DB_PORT=3306
DB_USER=chakhan_app
DB_PASSWORD=$(openssl rand -hex 24)
DB_NAME=chakhan_sangjo
HOST=127.0.0.1
PORT=8000
TRUST_PROXY=1
EOF
  )
fi
DB_PASSWORD="$(sed -n 's/^DB_PASSWORD=//p' "$ENV_FILE")"
[[ -n "$DB_PASSWORD" ]] || die "$ENV_FILE 에 DB_PASSWORD가 없습니다."
mysql --default-character-set=utf8mb4 < "$SRC/schema.sql"
mysql <<EOF
CREATE USER IF NOT EXISTS 'chakhan_app'@'localhost' IDENTIFIED BY '$DB_PASSWORD';
ALTER USER 'chakhan_app'@'localhost' IDENTIFIED BY '$DB_PASSWORD';
GRANT INSERT ON chakhan_sangjo.* TO 'chakhan_app'@'localhost';
EOF

echo "== 웹 서버"
id chakhan >/dev/null 2>&1 || useradd --system --home-dir "$APP" --shell /usr/sbin/nologin chakhan
install -d -m 755 "$APP"
install -m 644 "$SRC/index.html" "$SRC/server.py" "$SRC/requirements.txt" "$APP/"
[[ -x "$APP/.venv/bin/pip" ]] || python3 -m venv "$APP/.venv"
"$APP/.venv/bin/pip" install -q --disable-pip-version-check -r "$APP/requirements.txt"
install -m 755 "$SRC/deploy/maintenance.sh" /usr/local/sbin/chakhan-maintenance
install -m 644 "$SRC"/deploy/*.service "$SRC"/deploy/*.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable -q chakhan-sangjo
systemctl restart chakhan-sangjo
systemctl enable -q --now chakhan-maintenance.timer

if [[ -n "$DOMAIN" ]]; then
  echo "$DOMAIN" > "$DOMAIN_FILE"
  sed "s/__DOMAIN__/$DOMAIN/" "$SRC/deploy/Caddyfile.domain" > /etc/caddy/Caddyfile
else
  install -m 644 "$SRC/deploy/Caddyfile.preview" /etc/caddy/Caddyfile
fi
caddy validate --adapter caddyfile --config /etc/caddy/Caddyfile >/dev/null 2>&1 || die "Caddy 설정이 올바르지 않습니다."
systemctl enable -q caddy
systemctl restart caddy

echo "== 확인"
curl -fsS --retry 20 --retry-delay 1 --retry-connrefused -o /dev/null http://127.0.0.1:8000/ \
  || die "웹 서버가 응답하지 않습니다. 확인: journalctl -u chakhan-sangjo -n 50"
/usr/local/sbin/chakhan-maintenance

if [[ -n "$DOMAIN" ]]; then
  echo "설치 완료: https://$DOMAIN (인증서 발급에 1~2분 걸릴 수 있습니다)"
else
  echo "설치 완료: 미리보기 상태입니다. http://서버IP 로 화면만 볼 수 있고 연락처 접수는 막혀 있습니다."
fi
