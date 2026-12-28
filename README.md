# CYBENOX

Console de Testes de Penetração Autônomos.

## Instalação em um comando

Pré-requisito: Docker instalado e aberto (Docker Desktop no Windows/macOS, Docker Engine no Linux).

Windows, no PowerShell:

```powershell
irm https://raw.githubusercontent.com/CYBENOX/CYBENOX/main/instalar.ps1 | iex
```

macOS/Linux, no Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/CYBENOX/CYBENOX/main/instalar.sh | bash
```

Depois de subir, abra `http://localhost:8787`. No primeiro acesso, use a tela `/setup` com o token impresso no log do servidor.

Use somente em alvos que você tem autorização para testar.
