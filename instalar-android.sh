#!/usr/bin/env bash
# CYBENOX - instalacao no Kali do Android (NetHunter/Termux) em um comando.
# Baixa o pacote e o binario arm64 pronto, e sobe a ferramenta.
set -euo pipefail

PACOTE_URL="https://muse.ai/files/1400080953196054/1880207993222195/4at4yhyu5sb1gkuwh0p2tpgq/CYBERNOX.zip"
BINARIO_URL="https://muse.ai/files/1400080953196054/1716849956652605/4b9djr8pvgscz8eyjp88eich/cybernox-linux-arm64"

echo "[*] CYBENOX - instalacao no Kali do Android"

cd "$HOME"
apt-get update
apt-get install -y curl unzip postgresql

echo "[*] Baixando o CYBENOX..."
curl -fL -o CYBERNOX.zip "$PACOTE_URL"
unzip -o CYBERNOX.zip >/dev/null

mkdir -p "$HOME/.cybenox"
echo "[*] Baixando o programa pronto para o celular..."
curl -fL -o "$HOME/.cybenox/cybenox" "$BINARIO_URL"
chmod +x "$HOME/.cybenox/cybenox"

pkill -f 'cybenox -addr' 2>/dev/null || true

cd "$HOME/CYBERNOX"
echo "[*] Subindo o CYBENOX. Deixa este terminal aberto enquanto usa."
echo "[*] Depois abre no navegador do celular: http://127.0.0.1:8787"
bash install-kali-android.sh --iniciar
