# CYBENOX - instalacao no Windows em um comando (PowerShell).
# Baixa o pacote, extrai na pasta do usuario e roda o instalador local.
# Pre-requisito: Docker Desktop instalado e aberto (backend WSL2).
# A janela NAO fecha sozinha: no fim ela espera voce apertar Enter.
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$PacoteUrl = 'https://muse.ai/files/1400080953196054/1880207993222195/4at4yhyu5sb1gkuwh0p2tpgq/CYBERNOX.zip'
$Pasta = Join-Path $HOME 'CYBERNOX'
$ArquivoZip = Join-Path $env:TEMP 'CYBERNOX.zip'
$Log = Join-Path $HOME 'CYBENOX-instalacao.log'

function Pausar {
    Write-Host ''
    Write-Host 'Aperte Enter para fechar esta janela.' -ForegroundColor Yellow
    [void](Read-Host)
}

try {
    Start-Transcript -Path $Log -Force | Out-Null
    Write-Host '[*] CYBENOX - instalacao no Windows' -ForegroundColor Cyan

    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Host '[x] Docker Desktop nao encontrado.' -ForegroundColor Red
        Write-Host '    Instale com: winget install -e --id Docker.DockerDesktop'
        Write-Host '    Depois abra o Docker Desktop, espere ele iniciar e rode o comando de novo.'
        Pausar
        return
    }

    $dockerOk = $false
    try { docker info *> $null; if ($LASTEXITCODE -eq 0) { $dockerOk = $true } } catch {}
    if (-not $dockerOk) {
        Write-Host '[x] O Docker esta instalado, mas nao esta aberto.' -ForegroundColor Red
        Write-Host '    Abra o Docker Desktop, espere ele terminar de iniciar e rode o comando de novo.'
        Pausar
        return
    }

    Write-Host '[*] Baixando o CYBENOX...' -ForegroundColor Cyan
    Invoke-WebRequest -Uri $PacoteUrl -OutFile $ArquivoZip

    Write-Host "[*] Extraindo em $Pasta ..." -ForegroundColor Cyan
    Expand-Archive -Path $ArquivoZip -DestinationPath $HOME -Force

    if (-not (Test-Path (Join-Path $Pasta 'install.ps1'))) {
        Write-Host '[x] Instalador nao encontrado depois de extrair.' -ForegroundColor Red
        Pausar
        return
    }

    Set-Location $Pasta
    Write-Host '[*] Instalando e subindo. Na primeira vez demora, porque compila as imagens...' -ForegroundColor Cyan
    Write-Host '[*] Nao feche esta janela enquanto instala.' -ForegroundColor Yellow

    # Roda em processo filho: se o instalador interno sair com erro, esta janela continua aberta.
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Pasta 'install.ps1') -Sim
    $codigo = $LASTEXITCODE

    if ($codigo -ne 0) {
        Write-Host "[x] A instalacao parou com erro (codigo $codigo)." -ForegroundColor Red
        Write-Host "    O registro ficou em: $Log"
        Write-Host '    Tira um print desta tela e manda, que a gente resolve.'
        Pausar
        return
    }

    Write-Host '[+] Pronto. Abra http://localhost:8787 no navegador.' -ForegroundColor Green
    Write-Host '    Primeiro acesso: tela /setup, com o token do log e a senha Cybernox@2026!'
    Write-Host '    Para ver o token: docker compose logs cybenox | Select-String "Setup token"'
    Pausar
}
catch {
    Write-Host "[x] Deu erro na instalacao: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host "    O registro ficou em: $Log"
    Write-Host '    Tira um print desta tela e manda, que a gente resolve.'
    Pausar
}
finally {
    try { Stop-Transcript | Out-Null } catch {}
}
