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

$PacoteUrl = 'https://codeload.github.com/BaaRai/ARTEX/zip/refs/heads/main'  # ARTEX original (continuacao da comunidade, AGPL-3.0)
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
    # Reconhece o WSL de qualquer jeito que ele esteja instalado:
    # caminho classico, comando no PATH ou respondendo ao --status.
    if (Test-Path (Join-Path $env:SystemRoot 'System32\wsl.exe')) { return $true }
    if (Get-Command wsl.exe -ErrorAction SilentlyContinue) { return $true }
    try {
        wsl.exe --status *> $null
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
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
        Write-Host '[+] WSL presente, nao vou reinstalar.' -ForegroundColor Green
        try { wsl.exe --set-default-version 2 *> $null } catch {}
        # Garante que a distro padrao (ex.: Ubuntu) esteja na versao 2, que o Docker exige
        try {
            $distros = wsl.exe --list --verbose 2>$null | Select-Object -Skip 1
            foreach ($linha in $distros) {
                if ($linha -match '^\s*\*?\s*(\S+)\s+\S+\s+1\s*$') {
                    Write-Host "[*] Convertendo a distro $($Matches[1]) para WSL2..." -ForegroundColor Cyan
                    wsl.exe --set-version $Matches[1] 2
                }
            }
        } catch {}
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


    # Diagnostico WSL: recurso ligado mas status incompativel geralmente e
    # VirtualMachinePlatform desligada, kernel velho ou virtualizacao da BIOS.
    try {
        $statusWsl = (wsl.exe --status 2>&1 | Out-String)
        Write-Host "[*] wsl --status:" -ForegroundColor DarkGray
        Write-Host $statusWsl -ForegroundColor DarkGray
    } catch {}
    try {
        dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart | Out-Null
        dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart | Out-Null
        bcdedit.exe /set hypervisorlaunchtype auto | Out-Null
        wsl.exe --update 2>$null | Out-Null
    } catch {}

    # Windows modificado/debloat costuma remover componentes do WSL/Hyper-V.
    # Se o status mostrar incompatibilidade, repara a imagem do Windows.
    if ($statusWsl -match 'incompat|not compatible|nao e compativel|não é compatível') {
        Write-Host '[*] WSL incompativel detectado. Reparando componentes do Windows (demora)...' -ForegroundColor Yellow
        try { DISM.exe /Online /Cleanup-Image /RestoreHealth } catch {}
        try { sfc.exe /scannow } catch {}
        try {
            dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart | Out-Null
            dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart | Out-Null
            dism.exe /online /enable-feature /featurename:HypervisorPlatform /all /norestart | Out-Null
            wsl.exe --update 2>$null | Out-Null
        } catch {}
        Write-Host '[!] Reparo feito. Se ainda nao subir, REINICIE o PC e rode o comando de novo.' -ForegroundColor Yellow
    }
    try {
        $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
        $virt = $cpu.VirtualizationFirmwareEnabled
        $hyper = (Get-CimInstance Win32_ComputerSystem).HypervisorPresent
        Write-Host "[*] Virtualizacao na BIOS: $virt | Hypervisor ativo: $hyper" -ForegroundColor DarkGray
        if (-not $virt -and -not $hyper) {
            Write-Host '[!] A virtualizacao esta DESLIGADA na BIOS desse PC.' -ForegroundColor Red
            Write-Host '    Sem ela o WSL2 e o Docker nao funcionam. Reinicie, entre na BIOS/UEFI' -ForegroundColor Red
            Write-Host '    e ative Intel VT-x / AMD-V (SVM Mode). Depois rode o comando de novo.' -ForegroundColor Red
        }
    } catch {}

    # Garante o backend WSL2 ligado nas configuracoes do Docker Desktop
    try {
        $dockerCfgDir = Join-Path $env:APPDATA 'Docker'
        $dockerCfg = Join-Path $dockerCfgDir 'settings-store.json'
        if (-not (Test-Path $dockerCfgDir)) { New-Item -ItemType Directory -Path $dockerCfgDir -Force | Out-Null }
        $cfg = @{}
        if (Test-Path $dockerCfg) {
            try { (Get-Content $dockerCfg -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $cfg[$_.Name] = $_.Value } } catch {}
        }
        $cfg['wslEngineEnabled'] = $true
        $cfg['integratedWslDistros'] = @()
        ($cfg | ConvertTo-Json) | Set-Content $dockerCfg -Encoding ASCII
    } catch {}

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
            # Docker nao conectou no WSL: reinicia a ponte WSL <-> Docker e tenta de novo
            Write-Host '[*] Docker nao conectou no WSL. Reiniciando a conexao...' -ForegroundColor Yellow
            try { Get-Process 'Docker Desktop' -ErrorAction SilentlyContinue | Stop-Process -Force } catch {}
            try { wsl.exe --shutdown } catch {}
            Start-Sleep -Seconds 5
            if (Test-Path $dockerDesktop) { Start-Process $dockerDesktop }
            $limite = (Get-Date).AddMinutes(4)
            while ((Get-Date) -lt $limite -and -not (Test-DockerPronto)) {
                Start-Sleep -Seconds 5
                Write-Host '    ...aguardando o Docker reconectar no WSL' -ForegroundColor DarkGray
            }
        }
        if (-not (Test-DockerPronto)) {
            Write-Host '[x] O Docker nao conseguiu conectar no WSL.' -ForegroundColor Red
            Write-Host '    Abra o Docker Desktop > Settings > General e marque "Use the WSL 2 based engine".' -ForegroundColor Red
            Write-Host '    Em Settings > Resources > WSL Integration, ative a sua distro (Ubuntu).' -ForegroundColor Red
            Write-Host '    Depois rode o mesmo comando de novo. Se pedir aceitar os termos, aceite.' -ForegroundColor Red
            Pausar
            return
        }
    }
    Write-Host '[+] Docker pronto.' -ForegroundColor Green

    # --- 4) Baixar o ARTEX original e subir como CYBENOX ---
    Write-Host '[*] Baixando a ferramenta completa (ARTEX original)...' -ForegroundColor Cyan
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
    if (-not $baixou) { throw 'Nao consegui baixar a ferramenta. Confira a internet e rode de novo.' }

    $Extraido = Join-Path $env:TEMP 'ARTEX-main'
    if (Test-Path $Extraido) { Remove-Item $Extraido -Recurse -Force }
    Expand-Archive -Path $ArquivoZip -DestinationPath $env:TEMP -Force
    if (-not (Test-Path (Join-Path $Extraido 'docker-compose.yml'))) {
        throw 'Pacote baixado sem docker-compose.yml. Rode de novo.'
    }
    # Preserva .env/dados de uma instalacao anterior, se houver
    $envAntigo = Join-Path $Pasta '.env'
    $envBackup = $null
    if (Test-Path $envAntigo) { $envBackup = Get-Content $envAntigo -Raw }
    if (Test-Path $Pasta) { Remove-Item $Pasta -Recurse -Force }
    Move-Item $Extraido $Pasta
    Set-Location $Pasta

    # --- Marca CYBERNOX (logo + nome na interface) ---
    Write-Host '[*] Aplicando a marca CYBERNOX...' -ForegroundColor Cyan
    try {
        Invoke-WebRequest -Uri 'https://raw.githubusercontent.com/CYBENOX/CYBENOX/main/logo.png' -OutFile 'web\public\logo.png' -UseBasicParsing
        Copy-Item 'web\public\logo.png' 'web\public\logo.webp' -Force
        Copy-Item 'web\public\logo.png' 'web\src\app\icon.png' -Force
    } catch { Write-Host '    logo nao baixou, seguindo sem ele' -ForegroundColor Yellow }
    Get-ChildItem -Path 'web\src' -Recurse -Include *.tsx,*.ts,*.json,*.css | ForEach-Object {
        $texto = Get-Content $_.FullName -Raw -Encoding UTF8
        if ($texto -match 'ARTEX') {
            $linhas = $texto -split "`n" | ForEach-Object {
                if ($_ -match 'api\.login|BaaRai/ARTEX|AGPL|LICENSE') { $_ }
                else { $_ -replace '\bARTEX\b', 'CYBERNOX' }
            }
            Set-Content $_.FullName -Value ($linhas -join "`n") -Encoding UTF8 -NoNewline
        }
    }
    $login = 'web\src\app\(auth)\login\page.tsx'
    $setup = 'web\src\app\(auth)\setup\page.tsx'
    $side  = 'web\src\app\(main)\_components\sidebar\app-sidebar.tsx'
    foreach ($arq in @($login, $setup)) {
        if (Test-Path $arq) {
            (Get-Content $arq -Raw) -replace 'width=\{160\} height=\{160\} className="relative brightness-0 invert"', 'width={340} height={44} className="relative"' | Set-Content $arq -NoNewline
        }
    }
    if (Test-Path $side) {
        (Get-Content $side -Raw) -replace 'width=\{40\} height=\{40\}', 'width={150} height={20}' | Set-Content $side -NoNewline
    }
    Write-Host '[+] Marca CYBERNOX aplicada.' -ForegroundColor Green

    if ($envBackup) {
        Set-Content -Path '.env' -Value $envBackup -Encoding ASCII
    } elseif (-not (Test-Path '.env')) {
        Copy-Item '.env.example' '.env'
        function Novo-Segredo {
            $b = New-Object byte[] 32
            [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
            return (-join ($b | ForEach-Object { $_.ToString('x2') }))
        }
        $envTexto = Get-Content '.env' -Raw
        $envTexto = $envTexto -replace '(?m)^POSTGRES_PASSWORD=.*$', ("POSTGRES_PASSWORD=" + (Novo-Segredo))
        $envTexto = $envTexto -replace '(?m)^ARTEX_RUNNER_TOKEN=.*$', ("ARTEX_RUNNER_TOKEN=" + (Novo-Segredo))
        Set-Content -Path '.env' -Value $envTexto -Encoding ASCII
        Write-Host '[+] Senhas internas geradas automaticamente (ficam so no .env deste PC).' -ForegroundColor Green
    }

    foreach ($porta in 8787, 8788) {
        $ocupada = Get-NetTCPConnection -LocalPort $porta -State Listen -ErrorAction SilentlyContinue
        if ($ocupada) { Write-Host "[!] Porta $porta ja esta em uso; se a ferramenta nao abrir, feche o programa que usa ela." -ForegroundColor Yellow }
    }
    Write-Host '[*] Compilando e subindo. Na primeira vez demora bastante, nao feche a janela...' -ForegroundColor Cyan
    docker compose build artex artex-runner
    if ($LASTEXITCODE -ne 0) {
        Write-Host '[*] Build falhou, tentando de novo (cache ajuda na segunda)...' -ForegroundColor Yellow
        docker compose build artex artex-runner
    }
    if ($LASTEXITCODE -ne 0) { throw "docker compose build falhou (codigo $LASTEXITCODE). Veja o log em $Log" }
    docker compose --profile build-only build artex-worker artex-egress-proxy
    if ($LASTEXITCODE -ne 0) { throw "build das imagens auxiliares falhou (codigo $LASTEXITCODE)." }
    docker compose up -d
    if ($LASTEXITCODE -ne 0) { throw "docker compose up falhou (codigo $LASTEXITCODE)." }

    Write-Host '[*] Esperando o console responder em http://localhost:8787 ...' -ForegroundColor Cyan
    $limite = (Get-Date).AddMinutes(5)
    $noAr = $false
    while ((Get-Date) -lt $limite -and -not $noAr) {
        try {
            $r = Invoke-WebRequest -Uri 'http://127.0.0.1:8787/api/health' -UseBasicParsing -TimeoutSec 5
            $noAr = ($r.StatusCode -eq 200)
        } catch { Start-Sleep -Seconds 5 }
    }

    Write-Host '[+] Pronto. Abra http://localhost:8787 no navegador.' -ForegroundColor Green
    Write-Host '    Primeiro acesso: tela /setup. Token de instalacao abaixo (se ja configurou antes, ignore):'
    try { docker compose logs artex | Select-String 'Setup token' | Select-Object -Last 1 } catch {}
    Write-Host '    Na tela /setup voce define a senha do console. Guarde bem.'
    Write-Host '    Use somente em alvos que voce tem autorizacao para testar.'
    Start-Process 'http://localhost:8787'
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
