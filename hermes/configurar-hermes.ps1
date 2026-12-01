# Configura o Hermes como assistente contábil no WhatsApp (modo Baileys / teste).
# Uso: abra o PowerShell nesta pasta e rode:
#   powershell -ExecutionPolicy Bypass -File .\configurar-hermes.ps1
# Nenhuma chave de API fica gravada neste script.

$ErrorActionPreference = 'Stop'
$Aqui = Split-Path -Parent $MyInvocation.MyCommand.Path

function Etapa($texto) { Write-Host "`n=== $texto ===" -ForegroundColor Cyan }
function Pausa($texto) { Read-Host "$texto (Enter para continuar)" | Out-Null }

if (-not (Get-Command hermes -ErrorAction SilentlyContinue)) {
    Write-Host "O comando 'hermes' não foi encontrado. Instale com:" -ForegroundColor Red
    Write-Host "  iex (irm https://hermes-agent.nousresearch.com/install.ps1)"
    exit 1
}

# --- Pasta de configuração do Hermes ---
$candidatos = @()
if ($env:HERMES_HOME) { $candidatos += $env:HERMES_HOME }
$candidatos += (Join-Path $env:USERPROFILE '.hermes')
$candidatos += (Join-Path $env:LOCALAPPDATA 'hermes')
$HermesHome = $candidatos | Where-Object { Test-Path (Join-Path $_ 'config.yaml') } | Select-Object -First 1
if (-not $HermesHome) { $HermesHome = $candidatos | Where-Object { Test-Path $_ } | Select-Object -First 1 }
if (-not $HermesHome) { $HermesHome = Join-Path $env:LOCALAPPDATA 'hermes' }

Write-Host "Pasta do Hermes detectada: $HermesHome" -ForegroundColor Yellow
$resp = Read-Host "Está correta? (s/n)"
if ($resp -notmatch '^[sS]') { $HermesHome = Read-Host "Digite o caminho correto" }
New-Item -ItemType Directory -Force -Path $HermesHome | Out-Null

Etapa "1/7 Diagnóstico"
hermes doctor
Pausa "Se apareceu erro acima, rode 'hermes update' antes de seguir."

Etapa "2/7 Modelo e chave de API"
Write-Host "Escolha o provedor (Anthropic ou OpenRouter), cole a chave quando o assistente pedir"
Write-Host "e selecione o modelo Claude Sonnet 5.5 na lista."
hermes model

Etapa "3/7 Persona do assistente (SOUL.md)"
$soul = Join-Path $HermesHome 'SOUL.md'
if (Test-Path $soul) {
    Copy-Item $soul "$soul.bak" -Force
    Write-Host "Backup do SOUL.md anterior salvo em $soul.bak"
}
Copy-Item (Join-Path $Aqui 'SOUL.md') $soul -Force
Write-Host "SOUL.md copiado para $soul" -ForegroundColor Green

Etapa "4/7 Números autorizados (.env)"
Write-Host "Digite os números que podem falar com o bot, separados por vírgula."
Write-Host "Formato: 55 + DDD + número, sem espaços nem '+'. Ex.: 5527999998888"
$numeros = (Read-Host "Números") -replace '[^\d,]', ''
if (-not $numeros) { Write-Host "Nenhum número informado. Abortando." -ForegroundColor Red; exit 1 }

$envFile = Join-Path $HermesHome '.env'
if (Test-Path $envFile) { Copy-Item $envFile "$envFile.bak" -Force }
$linhas = @()
if (Test-Path $envFile) {
    $linhas = Get-Content $envFile | Where-Object { $_ -notmatch '^\s*WHATSAPP_(ENABLED|MODE|ALLOWED_USERS|ALLOW_ALL_USERS)\s*=' }
}
$linhas += 'WHATSAPP_ENABLED=true'
$linhas += 'WHATSAPP_MODE=bot'
$linhas += "WHATSAPP_ALLOWED_USERS=$numeros"
$linhas += 'WHATSAPP_ALLOW_ALL_USERS=false'
[System.IO.File]::WriteAllLines($envFile, [string[]]$linhas)  # UTF-8 sem BOM
Write-Host ".env atualizado (backup em $envFile.bak)" -ForegroundColor Green

Etapa "5/7 Ajustes do WhatsApp (config.yaml)"
$cfg = Join-Path $HermesHome 'config.yaml'
if (Test-Path $cfg) { Copy-Item $cfg "$cfg.bak" -Force }
Get-Content (Join-Path $Aqui 'config-whatsapp.yaml') -Encoding UTF8 -Raw | Set-Clipboard
Write-Host "O trecho de configuração foi copiado para a área de transferência."
Write-Host "O Bloco de Notas vai abrir o config.yaml: cole no final, salve e feche."
Write-Host "(Se já existir uma seção 'whatsapp:' ou 'gateway:', junte as chaves em vez de duplicar.)"
if (-not (Test-Path $cfg)) { New-Item -ItemType File -Path $cfg | Out-Null }
Start-Process notepad $cfg -Wait

Etapa "6/7 SEGURANÇA: desligar ferramentas perigosas no WhatsApp"
Write-Host "Na tela a seguir, escolha a plataforma WhatsApp e DESATIVE:" -ForegroundColor Yellow
Write-Host "  terminal, arquivos (file), execução de código, navegador e tudo que não for conversa."
Write-Host "O bot só precisa conversar. Sem isso, um cliente poderia pedir que ele rode comandos no seu PC."
Pausa "Pronto para abrir 'hermes tools'?"
hermes tools

Etapa "7/7 Conectar o WhatsApp (QR Code)"
Write-Host "Use um chip SEPARADO, não o número principal da Externa (risco de banimento)."
Write-Host "No celular: WhatsApp > Dispositivos conectados > Conectar dispositivo > aponte para o QR."
Pausa "Pronto para mostrar o QR Code?"
hermes whatsapp

Etapa "Concluído"
Write-Host "Para testar em primeiro plano:   hermes gateway"
Write-Host "Para rodar como serviço:         hermes gateway install   e depois   hermes gateway start"
Write-Host "Mande 'Oi, preciso emitir uma nota' de um número autorizado para testar."
$iniciar = Read-Host "Iniciar o gateway agora? (s/n)"
if ($iniciar -match '^[sS]') { hermes gateway }
