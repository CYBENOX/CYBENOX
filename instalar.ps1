# CYBERNOX - instalacao no Windows em um comando (PowerShell).
# Baixa o pacote, extrai na pasta do usuario e roda o instalador local.
# Pre-requisito: Docker Desktop instalado e aberto (backend WSL2).
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$PacoteUrl = 'https://muse.ai/files/1400080953196054/1880207993222195/4at4yhyu5sb1gkuwh0p2tpgq/CYBERNOX.zip'
$Pasta = Join-Path $HOME 'CYBERNOX'
$ArquivoZip = Join-Path $env:TEMP 'CYBERNOX.zip'

Write-Host '[*] CYBERNOX - instalacao no Windows' -ForegroundColor Cyan

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Write-Host '[x] Docker Desktop nao encontrado.' -ForegroundColor Red
    Write-Host '    Instale com: winget install -e --id Docker.DockerDesktop'
    Write-Host '    Depois abra o Docker Desktop, espere ele iniciar e rode o comando de novo.'
    exit 1
}

Write-Host '[*] Baixando o CYBERNOX...' -ForegroundColor Cyan
Invoke-WebRequest -Uri $PacoteUrl -OutFile $ArquivoZip

Write-Host "[*] Extraindo em $Pasta ..." -ForegroundColor Cyan
Expand-Archive -Path $ArquivoZip -DestinationPath $HOME -Force

if (-not (Test-Path (Join-Path $Pasta 'install.ps1'))) {
    Write-Host '[x] Instalador nao encontrado depois de extrair.' -ForegroundColor Red
    exit 1
}

Set-Location $Pasta
Write-Host '[*] Instalando e subindo. Na primeira vez demora, porque compila as imagens...' -ForegroundColor Cyan
& .\install.ps1 -Sim

Write-Host '[+] Pronto. Abra http://localhost:8787 no navegador.' -ForegroundColor Green
Write-Host '    Primeiro acesso: tela /setup, com o token do log e a senha Cybernox@2026!'
Write-Host '    Para ver o token: docker compose logs cybenox | Select-String "Setup token"'
