# WHOAMI ESP32 (Crowley Tool) - Gravador de firmware via esptool
# Uso:
#   powershell -ExecutionPolicy Bypass -File .\gravar_firmware.ps1
#   powershell -ExecutionPolicy Bypass -File .\gravar_firmware.ps1 -Erase
#   powershell -ExecutionPolicy Bypass -File .\gravar_firmware.ps1 -Port COM5
#   powershell -ExecutionPolicy Bypass -File .\gravar_firmware.ps1 -Merged
#
# -Erase  : apaga a flash inteira antes de gravar (recomendado se vier de outro firmware)
# -Merged : grava a imagem unica WHOAMI_ESP32_merged.bin em 0x0 (em vez dos 3 arquivos)
param(
    [string]$Port = "",
    [int]$Baud = 460800,
    [switch]$Erase,
    [switch]$Merged
)

$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$root = Split-Path -Parent $scriptDir
if (-not (Test-Path (Join-Path $root 'bin'))) { $root = $scriptDir }
$bin = Join-Path $root 'bin'

$boot   = Join-Path $bin 'bootloader.bin'
$part   = Join-Path $bin 'partition-table.bin'
$app    = Join-Path $bin 'esp32-wifi-penetration-tool.bin'
$mergedBin = Join-Path $bin 'WHOAMI_ESP32_merged.bin'

function Write-Info($msg) { Write-Host $msg }
function Write-Ok($msg)   { Write-Host $msg -ForegroundColor Green }
function Write-Warn($msg) { Write-Host $msg -ForegroundColor Yellow }
function Write-Err($msg)  { Write-Host $msg -ForegroundColor Red }

function Test-PythonBase($exe, $prefix) {
    try {
        $a = @($prefix) + @('--version')
        $out = & $exe @a 2>&1 | Out-String
        return ($LASTEXITCODE -eq 0)
    } catch { return $false }
}

function Test-EsptoolCand($cand) {
    try {
        $a = @($cand.Prefix) + @('version')
        $out = & $cand.Exe @a 2>&1 | Out-String
        return ($LASTEXITCODE -eq 0 -and $out -match 'esptool')
    } catch { return $false }
}

function Get-Esptool {
    $cands = New-Object System.Collections.ArrayList

    if ($env:WHOAMI_ESPTOOL_PYTHON) {
        [void]$cands.Add(@{ Exe = $env:WHOAMI_ESPTOOL_PYTHON; Prefix = @('-m','esptool'); Label = $env:WHOAMI_ESPTOOL_PYTHON })
    }
    $localVenv = Join-Path $root '_esptool_env\Scripts\python.exe'
    if (Test-Path $localVenv) {
        [void]$cands.Add(@{ Exe = $localVenv; Prefix = @('-m','esptool'); Label = $localVenv })
    }
    [void]$cands.Add(@{ Exe = 'python';  Prefix = @('-m','esptool'); Label = 'python -m esptool' })
    [void]$cands.Add(@{ Exe = 'py';      Prefix = @('-3','-m','esptool'); Label = 'py -3 -m esptool' })
    [void]$cands.Add(@{ Exe = 'python3'; Prefix = @('-m','esptool'); Label = 'python3 -m esptool' })

    foreach ($c in $cands) {
        if (Test-EsptoolCand $c) { return $c }
    }

    # Nao encontrou esptool: tenta criar um ambiente Python local e instalar
    Write-Warn 'esptool nao encontrado neste computador.'
    Write-Info 'Criando ambiente local "_esptool_env" e instalando o esptool (precisa de internet)...'

    $bases = @(
        @{ Exe = 'py';     Prefix = @('-3') },
        @{ Exe = 'python'; Prefix = @() }
    )
    $base = $null
    foreach ($b in $bases) {
        if (Test-PythonBase $b.Exe $b.Prefix) { $base = $b; break }
    }
    if (-not $base) {
        throw ("Python 3 nao encontrado. Instale o Python 3 em https://www.python.org/downloads/ (marque 'Add python.exe to PATH') e rode este script de novo. " +
               "Alternativa: use o ESP Flash Download Tool com os arquivos da pasta bin (veja o MANUAL_COMPLETO).")
    }

    $venv = Join-Path $root '_esptool_env'
    $a = @($base.Prefix) + @('-m','venv',$venv)
    & $base.Exe @a
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao criar o ambiente Python local (venv).' }
    $venvPy = Join-Path $venv 'Scripts\python.exe'
    if (-not (Test-Path $venvPy)) { throw 'Falha: python do ambiente local nao encontrado.' }

    & $venvPy -m pip install --disable-pip-version-check --quiet esptool
    if ($LASTEXITCODE -ne 0) {
        throw 'Falha ao instalar o esptool (verifique a internet). Alternativa: use o ESP Flash Download Tool com os arquivos da pasta bin.'
    }

    $cand = @{ Exe = $venvPy; Prefix = @('-m','esptool'); Label = $venvPy }
    if (Test-EsptoolCand $cand) { return $cand }
    throw 'esptool instalado, mas nao respondeu ao teste "version".'
}

function Get-BoardPort {
    # 1) CH9102 / CP210x / CH340 conhecidos: le a PortName real no registro
    $devs = @()
    try {
        $devs = @(Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object {
            $_.Class -eq 'Ports' -and $_.FriendlyName -match 'CH9102|CP210\d|CH340|CH341'
        })
    } catch {
        try {
            $devs = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object {
                $_.Name -match 'CH9102|CP210\d|CH340|CH341'
            } | ForEach-Object {
                [pscustomobject]@{ FriendlyName = $_.Name; InstanceId = $_.PNPDeviceID; Status = $_.Status }
            })
        } catch { }
    }
    foreach ($d in $devs) {
        $key = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($d.InstanceId)\Device Parameters"
        $pn = (Get-ItemProperty -Path $key -ErrorAction SilentlyContinue).PortName
        if ($pn -and ("$pn" -match '^COM\d+$')) {
            return [pscustomobject]@{ Port = "$pn"; Name = $d.FriendlyName; Status = $d.Status }
        }
    }
    return $null
}

function Get-SerialPorts {
    try { return @([System.IO.Ports.SerialPort]::GetPortNames()) } catch { return @() }
}

try {
    Write-Info ''
    Write-Info '  WHOAMI ESP32 // Crowley Tool - gravador de firmware'
    Write-Info '  ================================================='
    Write-Info ''

    # ---- valida arquivos ----
    if ($Merged) {
        if (-not (Test-Path $mergedBin)) { throw "Arquivo nao encontrado: $mergedBin" }
    } else {
        foreach ($f in @($boot, $part, $app)) {
            if (-not (Test-Path $f)) { throw "Arquivo nao encontrado: $f" }
        }
    }

    # ---- localiza esptool ----
    $esptool = Get-Esptool
    Write-Info ("  esptool : " + $esptool.Label)

    # ---- detecta porta ----
    if (-not $Port) {
        $b = Get-BoardPort
        if ($b) {
            $Port = $b.Port
            if ($b.Status -and $b.Status -ne 'OK') {
                throw ("A placa foi encontrada ('" + $b.Name + "'), mas o Windows reporta Status=" + $b.Status + ". " +
                       "Desconecte e reconecte o cabo USB do ESP32 (de preferencia em outra porta USB) e rode de novo. " +
                       "Se o problema persistir, veja a secao 'Erro 31 / conflito de COM' no MANUAL_COMPLETO.")
            }
        } else {
            $ports = Get-SerialPorts
            if ($ports.Count -eq 1) {
                $Port = $ports[0]
            } else {
                $lista = if ($ports.Count -gt 0) { $ports -join ', ' } else { '(nenhuma)' }
                throw ("Nao consegui detectar automaticamente a porta do ESP32. Portas COM encontradas: " + $lista + ". " +
                       "Conecte o ESP32 por USB (cabo de dados) ou informe a porta: GRAVAR_FIRMWARE.bat -Port COM5")
            }
        }
    } else {
        $Port = $Port.Trim().ToUpper().Replace('\\.\','')
        if ($Port -notmatch '^COM\d+$') {
            if ($Port -match '^\d+$') { $Port = "COM$Port" } else { throw "Porta invalida: $Port (use o formato COM5)" }
        }
    }

    Write-Info ("  Porta   : " + $Port + "  @ " + $Baud + " baud")
    if ($Merged) {
        Write-Info ("  Modo    : imagem unica WHOAMI_ESP32_merged.bin -> 0x0")
    } else {
        Write-Info ("  bootloader     -> 0x1000")
        Write-Info ("  tabela partes  -> 0x8000")
        Write-Info ("  aplicacao      -> 0x10000")
    }
    if ($Erase) { Write-Warn '  Modo    : APAGAR a flash inteira antes de gravar (-Erase)' }
    Write-Info ''

    # ---- grava ----
    if ($Erase) {
        Write-Warn '  Apagando toda a flash (erase-flash)...'
        $a = @($esptool.Prefix) + @('--chip','esp32','-p',$Port,'-b',"$Baud",'--before','default-reset','--after','no-reset','erase-flash')
        & $esptool.Exe @a
        if ($LASTEXITCODE -ne 0) {
            throw 'Falha ao apagar a flash. Verifique o cabo/porta USB e, se preciso, entre em modo download (segure BOOT, aperte e solte EN/RST, solte BOOT).'
        }
        Write-Ok '  Flash apagada com sucesso.'
        Write-Info ''
    }

    if ($Merged) {
        $a = @($esptool.Prefix) + @('--chip','esp32','-p',$Port,'-b',"$Baud",'--before','default-reset','--after','hard-reset',
              'write-flash','-z','--flash-mode','dio','--flash-freq','40m','--flash-size','detect','0x0',$mergedBin)
    } else {
        $a = @($esptool.Prefix) + @('--chip','esp32','-p',$Port,'-b',"$Baud",'--before','default-reset','--after','hard-reset',
              'write-flash','-z','--flash-mode','dio','--flash-freq','40m','--flash-size','detect',
              '0x1000',$boot,'0x8000',$part,'0x10000',$app)
    }
    & $esptool.Exe @a
    if ($LASTEXITCODE -ne 0) {
        throw 'Falha na gravacao. Verifique o cabo/porta USB e tente entrar em modo download: segure BOOT, aperte e solte EN/RST, solte BOOT.'
    }

    Write-Info ''
    Write-Ok '  Firmware gravado com sucesso!'
    Write-Info '  1) Conecte no Wi-Fi  Crowley  (senha Crowley1-)'
    Write-Info '  2) Abra no navegador  http://192.168.4.1'
    Write-Info '  3) Escolha WI-FI ou BLUETOOTH'
    Write-Info ''
    exit 0
}
catch {
    Write-Info ''
    Write-Err ("  ERRO: " + $_.Exception.Message)
    Write-Info ''
    exit 1
}
