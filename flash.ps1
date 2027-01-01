# Grava o firmware do ESP32-WROOM-32 (Crowley Tool) via esptool.
# Uso:  powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Port COM5
#       powershell -ExecutionPolicy Bypass -File .\flash.ps1 -Erase -Port COM5
#       (sem -Port, detecta automaticamente o adaptador USB-Enhanced-SERIAL CH9102)
#       (-Erase apaga a flash inteira antes de gravar o firmware novo)
param(
    [string]$Port = "",
    [int]$Baud = 460800,
    [switch]$Erase
)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$build = Join-Path $root "build"
$boot = Join-Path $build "bootloader\bootloader.bin"
$part = Join-Path $build "partition_table\partition-table.bin"
$app  = Join-Path $build "esp32-wifi-penetration-tool.bin"

foreach ($f in @($boot, $part, $app)) {
    if (-not (Test-Path $f)) { throw "Arquivo nao encontrado: $f (compile o projeto antes)" }
}

$py = $null
$candidates = @(
    (Join-Path $root ".flash-venv\Scripts\python.exe"),
    (Join-Path (Split-Path -Parent $root) ".flash-venv\Scripts\python.exe")
)
foreach ($c in $candidates) { if (Test-Path $c) { $py = $c; break } }
if (-not $py) {
    $sys = Get-Command python -ErrorAction SilentlyContinue
    if ($sys) {
        try {
            $out = & $sys.Source -m esptool version 2>&1 | Out-String
            if ($LASTEXITCODE -eq 0) { $py = $sys.Source }
        } catch { }
    }
}
if (-not $py) {
    throw "Python com esptool nao encontrado. Rode uma vez: python -m venv .flash-venv; .\.flash-venv\Scripts\python.exe -m pip install esptool"
}

if (-not $Port) {
    # 1) tenta achar o adaptador USB-Serial da placa (CH9102) e usar a porta dele
    $ch = Get-CimInstance Win32_PnPEntity | Where-Object { $_.Name -match 'USB-Enhanced-SERIAL CH9102' } | Select-Object -First 1
    if ($ch) {
        if ($ch.Status -ne 'OK' -or $ch.ConfigManagerErrorCode -ne 0) {
            throw ("Adaptador USB-Serial CH9102 encontrado, mas o Windows reporta Status=$($ch.Status) (erro $($ch.ConfigManagerErrorCode)). " +
                   "Desconecte e reconecte o cabo USB do ESP32 (ou troque a porta USB) e rode de novo.")
        }
        # a porta real fica no registro (o nome amigavel pode ficar desatualizado)
        $dev = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.FriendlyName -match 'USB-Enhanced-SERIAL CH9102' } | Select-Object -First 1
        if ($dev) {
            $key = "HKLM:\SYSTEM\CurrentControlSet\Enum\$($dev.InstanceId)\Device Parameters"
            $pn = (Get-ItemProperty -Path $key -ErrorAction SilentlyContinue).PortName
            if ($pn -match '^COM\d+$') { $Port = $pn }
        }
        if (-not $Port) {
            $m = [regex]::Match($ch.Name, 'COM\d+')
            if ($m.Success) { $Port = $m.Value }
        }
    }
    # 2) se nao achou o CH9102, usa a logica antiga (apenas 1 porta COM)
    if (-not $Port) {
        $ports = @([System.IO.Ports.SerialPort]::GetPortNames())
        if ($ports.Count -eq 1) {
            $Port = $ports[0]
        } elseif ($ports.Count -eq 0) {
            throw "Nenhuma porta COM detectada. Conecte o ESP32 pelo USB (com cabo de dados) e veja a porta no Gerenciador de Dispositivos."
        } else {
            throw ("Mais de uma porta COM encontrada e o CH9102 nao foi localizado: " + ($ports -join ", ") + ". Informe a do ESP32 com -Port COMx.")
        }
    }
}

Write-Host ""
Write-Host "  Crowley Tool // gravando firmware no ESP32" -ForegroundColor Green
Write-Host "  Porta: $Port  Baud: $Baud" -ForegroundColor Green
Write-Host "  bootloader  -> 0x1000" -ForegroundColor Gray
Write-Host "  partitions  -> 0x8000" -ForegroundColor Gray
Write-Host "  aplicacao   -> 0x10000" -ForegroundColor Gray
Write-Host ""

if ($Erase) {
    Write-Host "  Apagando toda a flash (erase-flash)..." -ForegroundColor Yellow
    & $py -m esptool --chip esp32 -p $Port -b $Baud --before default-reset --after no-reset erase-flash
    if ($LASTEXITCODE -ne 0) {
        throw "Falha ao apagar a flash. Verifique a porta COM, o cabo USB e (se preciso) segure BOOT ao conectar."
    }
    Write-Host "  Flash apagada com sucesso." -ForegroundColor Green
    Write-Host ""
}

& $py -m esptool --chip esp32 -p $Port -b $Baud --before default-reset --after hard-reset `
    write-flash -z --flash-mode dio --flash-freq 40m --flash-size detect `
    0x1000 $boot 0x8000 $part 0x10000 $app
if ($LASTEXITCODE -ne 0) {
    throw "Falha na gravacao. Verifique a porta COM, o cabo USB e (se preciso) segure BOOT ao conectar."
}

Write-Host ""
Write-Host "  Firmware gravado com sucesso!" -ForegroundColor Green
Write-Host "  1) Conecte no Wi-Fi  Crowley  (senha Crowley1-)" -ForegroundColor Green
Write-Host "  2) Abra no navegador  http://192.168.4.1" -ForegroundColor Green
Write-Host "  3) Escolha WI-FI ou BLUETOOTH" -ForegroundColor Green
Write-Host ""
