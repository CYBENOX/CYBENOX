#!/usr/bin/env bash
# CYBENOX - instalacao no macOS/Linux em um comando.
# Baixa o pacote, extrai na pasta do usuario e roda o instalador local.
# Pre-requisito: Docker instalado e aberto (Docker Desktop no macOS, Docker Engine no Linux).
set -euo pipefail

PACOTE_URL="https://muse.ai/files/1400080953196054/1880207993222195/4at4yhyu5sb1gkuwh0p2tpgq/CYBERNOX.zip"
PASTA="$HOME/CYBERNOX"
ZIP="$(mktemp -t CYBERNOX.XXXXXX.zip)"

echo "[*] CYBENOX - instalacao no macOS/Linux"

if ! command -v docker >/dev/null 2>&1; then
  echo "[x] Docker nao encontrado. Instale e abra o Docker, depois rode o comando de novo."
  exit 1
fi

echo "[*] Baixando o CYBENOX..."
curl -fL -o "$ZIP" "$PACOTE_URL"

echo "[*] Extraindo em $PASTA ..."
unzip -o "$ZIP" -d "$HOME" >/dev/null

cd "$PASTA"
chmod +x install.sh
echo "[*] Instalando e subindo. Na primeira vez demora, porque compila as imagens..."
./install.sh --docker --sim

echo "[+] Pronto. Abra http://localhost:8787 no navegador."
echo "    Primeiro acesso: tela /setup, com o token do log e a senha Cybernox@2026!"
echo "    Para ver o token: docker compose logs cybenox | grep 'Setup token'"
