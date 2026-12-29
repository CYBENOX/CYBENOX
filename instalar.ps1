# CYBENOX - instalacao no Windows em um comando (PowerShell).
# Agora ele resolve sozinho o erro mais comum: WSL2 ausente (o Docker Desktop
# abre com "There was a problem with WSL / wsl.exe not found").
# Fluxo: 1) pede administrador se precisar; 2) instala/ativa o WSL2 se faltar
# (pode pedir um reinicio, depois e so rodar o comando de novo);
# 3) instala o Docker Desktop se faltar e espera ele subir;
# 4) baixa o pacote do CYBENOX, extrai e roda o instalador local.
# A janela NAO fecha sozinha: no fim ela espera voce apertar Enter.
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$PacoteUrl = 'https://muse.ai/files/1400080953196054/1880207993222195/4at4yhyu5sb1gkuwh0p2tpgq/CYBERNOX.zip'
$InstalarUrl = 'https://raw.githubusercontent.com/CYBENOX/CYBENOX/main/instalar.ps1'
$Pasta = Join-Path $HOME 'CYBERNOX'
$ArquivoZip = Join-Path $env:TEMP 'CYBERNOX.zip'
$Log = Join-Path $HOME 'CYBENOX-instalacao.log'

function Pausar {
    Write-Host ''
    Write-Host 'Aperte Enter para fechar esta janela.' -ForegroundColor Yellow
    [void](Read-Host)
}

function Test-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Test-Wsl {
    return (Test-Path (Join-Path $env:SystemRoot 'System32\wsl.exe'))
}

function Test-DockerPronto {
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { return $false }
    try {
        docker info *> $null
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
}

try {
    Start-Transcript -Path $Log -Force | Out-Null
    Write-Host '[*] CYBENOX - instalacao no Windows' -ForegroundColor Cyan

    # --- 1) Administrador (necessario para instalar WSL2/Docker) ---
    if (-not (Test-Admin)) {
        Write-Host '[*] Preciso de permissao de administrador para preparar o WSL2/Docker.' -ForegroundColor Yellow
        Write-Host '    Vai abrir uma janela nova pedindo confirmacao (UAC). Clique em Sim.' -ForegroundColor Yellow
        $cmd = "irm $InstalarUrl | iex"
        Start-Process powershell.exe -Verb RunAs -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $cmd)
        Pausar
        return
    }

    # --- 2) WSL2 (era o erro da foto: wsl.exe nao encontrado) ---
    if (-not (Test-Wsl)) {
        Write-Host '[*] WSL2 nao encontrado. Instalando e ativando os recursos do Windows...' -ForegroundColor Cyan
        dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart | Out-Null
        dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart | Out-Null
        try { wsl.exe --install --no-distribution } catch {}
        try { wsl.exe --set-default-version 2 } catch {}
        if (-not (Test-Wsl)) {
            Write-Host '[!] O WSL2 foi preparado, mas o Windows precisa REINICIAR para concluir.' -ForegroundColor Yellow
            Write-Host '    Depois do reinicio, rode o mesmo comando de instalacao de novo:' -ForegroundColor Yellow
            Write-Host "    irm $InstalarUrl | iex" -ForegroundColor Cyan
            $resp = Read-Host 'Reiniciar agora? (S/N)'
            if ($resp -match '^[sS]') { Restart-Computer -Force }
            Pausar
            return
        }
        Write-Host '[+] WSL2 instalado.' -ForegroundColor Green
    } else {
        try { wsl.exe --update } catch {}
        try { wsl.exe --set-default-version 2 } catch {}
        Write-Host '[+] WSL2 presente.' -ForegroundColor Green
    }

    # --- 3) Docker Desktop ---
    if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
        Write-Host '[*] Docker Desktop nao encontrado. Instalando...' -ForegroundColor Cyan
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            winget install -e --id Docker.DockerDesktop --accept-package-agreements --accept-source-agreements
            $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
        }
        if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
            Write-Host '[*] winget nao resolveu, baixando o instalador oficial do Docker...' -ForegroundColor Cyan
            $dockerExe = Join-Path $env:TEMP 'DockerDesktopInstaller.exe'
            Invoke-WebRequest -Uri 'https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe' -OutFile $dockerExe -UseBasicParsing
            Start-Process $dockerExe -ArgumentList @('install', '--quiet', '--accept-license', '--backend=wsl-2') -Wait
            $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
        }
        if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
            Write-Host '[x] Nao consegui instalar o Docker Desktop automaticamente.' -ForegroundColor Red
            Write-Host '    Reinicie o PC e rode o comando de novo; ele continua daqui.' -ForegroundColor Red
            Pausar
            return
        }
        Write-Host '[+] Docker Desktop instalado.' -ForegroundColor Green
    }

    if (-not (Test-DockerPronto)) {
        Write-Host '[*] Abrindo o Docker Desktop e esperando ele subir...' -ForegroundColor Cyan
        $dockerDesktop = Join-Path $env:ProgramFiles 'Docker\Docker\Docker Desktop.exe'
        if (Test-Path $dockerDesktop) { Start-Process $dockerDesktop }
        $limite = (Get-Date).AddMinutes(4)
        while ((Get-Date) -lt $limite -and -not (Test-DockerPronto)) {
            Start-Sleep -Seconds 5
            Write-Host '    ...aguardando o Docker' -ForegroundColor DarkGray
        }
        if (-not (Test-DockerPronto)) {
            Write-Host '[x] O Docker nao subiu a tempo.' -ForegroundColor Red
            Write-Host '    Se ele mostrar erro de WSL, reinicie o PC e rode o comando de novo.' -ForegroundColor Red
            Write-Host '    Se pedir para aceitar os termos na primeira abertura, aceite e rode de novo.' -ForegroundColor Red
            Pausar
            return
        }
    }
    Write-Host '[+] Docker pronto.' -ForegroundColor Green

    # --- 4) Baixar e instalar o CYBENOX ---
    Write-Host '[*] Baixando o CYBENOX...' -ForegroundColor Cyan
    $baixou = $false
    for ($tentativa = 1; $tentativa -le 3 -and -not $baixou; $tentativa++) {
        try {
            Invoke-WebRequest -Uri $PacoteUrl -OutFile $ArquivoZip -UseBasicParsing
            $baixou = (Test-Path $ArquivoZip) -and ((Get-Item $ArquivoZip).Length -gt 0)
        } catch {
            Write-Host "    download falhou (tentativa $tentativa de 3), tentando de novo..." -ForegroundColor Yellow
            Start-Sleep -Seconds 3
        }
    }
    if (-not $baixou) { throw 'Nao consegui baixar o pacote do CYBENOX. Confira a internet e rode de novo.' }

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
    Write-Host '    Primeiro acesso: tela /setup, com o token do log. Defina sua senha la.'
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
