#!/usr/bin/env bash
# CYBERNOX no Kali (NetHunter/Android com root ou Kali normal) - sem Docker.
# Uso: curl -fsSL https://raw.githubusercontent.com/CYBENOX/CYBENOX/main/instalar-kali.sh | bash
set -euo pipefail
info(){ printf '\033[36m[*]\033[0m %s\n' "$*"; }
ok(){ printf '\033[32m[+]\033[0m %s\n' "$*"; }
die(){ printf '\033[31m[x]\033[0m %s\n' "$*" >&2; exit 1; }
[ "$(id -u)" = "0" ] || die "Rode como root (no NetHunter: abra o terminal Kali, que ja e root)."

DIR="${HOME:-/root}/CYBERNOX"
info "Instalando dependencias (postgresql, golang, nodejs)..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get install -y -qq curl unzip git postgresql golang nodejs npm ca-certificates >/dev/null
ok "Dependencias prontas: $(go version), node $(node -v)"

if [ -n "${ARTEX_PG_DSN:-}" ]; then
  ok "Usando banco externo (ARTEX_PG_DSN), pulando PostgreSQL local."
else
info "Subindo o PostgreSQL..."
# Android/proot nao tem shmget: troca memoria compartilhada SysV por mmap.
for d in /etc/postgresql/*/main; do
  [ -d "$d" ] || continue
  mkdir -p "$d/conf.d"
  printf '%s\n' 'shared_memory_type = mmap' 'dynamic_shared_memory_type = posix' > "$d/conf.d/zz-cybernox.conf"
  sed -i "s/^#*shared_memory_type.*/shared_memory_type = mmap/; s/^#*dynamic_shared_memory_type.*/dynamic_shared_memory_type = posix/" "$d/postgresql.conf"
done
mkdir -p /dev/shm && mount -t tmpfs -o size=512M tmpfs /dev/shm 2>/dev/null || true
service postgresql start 2>/dev/null || pg_ctlcluster "$(ls /etc/postgresql | head -1)" main start 2>/dev/null || true
sleep 2
PASS_FILE="$DIR/.pgpass"
mkdir -p "$DIR"
if [ -f "$PASS_FILE" ]; then PG_PASS="$(cat "$PASS_FILE")"; else
  PG_PASS="$(head -c 18 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 24)"
  printf '%s' "$PG_PASS" > "$PASS_FILE"; chmod 600 "$PASS_FILE"
fi
su postgres -c "psql -tc \"SELECT 1 FROM pg_roles WHERE rolname='artex'\" | grep -q 1 || psql -c \"CREATE USER artex WITH PASSWORD '$PG_PASS'\"" >/dev/null
su postgres -c "psql -tc \"SELECT 1 FROM pg_database WHERE datname='artex'\" | grep -q 1 || createdb -O artex artex" >/dev/null
ok "Banco artex pronto."
fi

if [ ! -f "$DIR/go.mod" ]; then
  info "Baixando a ferramenta completa..."
  TMP="$(mktemp -d)"
  curl -fsSL --retry 3 -o "$TMP/a.zip" https://codeload.github.com/BaaRai/ARTEX/zip/refs/heads/main
  unzip -q "$TMP/a.zip" -d "$TMP"
  cp -a "$TMP"/ARTEX-main/. "$DIR"/
  rm -rf "$TMP"
fi
cd "$DIR"

info "Aplicando nome e logo CYBERNOX..."
curl -fsSL -o web/public/logo.png https://raw.githubusercontent.com/CYBENOX/CYBENOX/main/logo.png || true
cp -f web/public/logo.png web/public/logo.webp 2>/dev/null || true
mkdir -p web/src/app && cp -f web/public/logo.png web/src/app/icon.png 2>/dev/null || true
grep -rl 'ARTEX' web/src --include='*.tsx' --include='*.ts' 2>/dev/null | while read -r f; do
  grep -v 'api.login\|BaaRai/ARTEX\|AGPL' "$f" | grep -q 'ARTEX' || continue
  sed -i '/api\.login\|BaaRai\/ARTEX\|AGPL/!s/ARTEX/CYBERNOX/g' "$f"
done

if [ -n "${ARTEX_PG_DSN:-}" ]; then
  printf '{"database":{"dsn":"%s"}}' "$ARTEX_PG_DSN" > config.json
else
cat > config.json <<JSON
{"database":{"host":"127.0.0.1","port":5432,"user":"artex","password":"$PG_PASS","dbname":"artex","sslmode":"disable"}}
JSON
fi
chmod 600 config.json

info "Compilando a interface (demora no celular)..."
( cd web && npm ci --ignore-scripts >/dev/null 2>&1 && npm run build:static >/dev/null 2>&1 ) || die "Build da interface falhou; veja se ha espaco/RAM livre."
rm -rf server/webui/dist && mkdir -p server/webui && cp -r web/out server/webui/dist
info "Compilando o CYBERNOX..."
CGO_ENABLED=0 go build -tags embedui -trimpath -o cybernox ./cmd/artex
ok "Pronto. Subindo em http://localhost:8787 (Ctrl-C para parar)"
exec ./cybernox
