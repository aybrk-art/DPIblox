#Requires -Version 5.1
param(
    [switch]$NoPause,
    [switch]$Silent
)

$RootDir = Split-Path -Parent $PSScriptRoot
$ByedpiDir = Join-Path $RootDir "byedpi"
$CiadpiExe = Join-Path $ByedpiDir "ciadpi.exe"
$SingboxExe = Join-Path $ByedpiDir "sing-box.exe"
$SingboxCfg = Join-Path $ByedpiDir "sing-box.json"
$StrategyFile = Join-Path $ByedpiDir "strategy.txt"

function Write-Info {
    param([string]$Msg, [string]$Color = "White")
    if (-not $Silent) { Write-Host $Msg -ForegroundColor $Color }
}

$listen8848 = Get-NetTCPConnection -LocalPort 8848 -State Listen -ErrorAction SilentlyContinue
$listen8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue

if ($listen8848 -and $listen8849) {
    Write-Info "[+] DPIblox tuneli zaten calisiyor (8848 & 8849)." "Green"
    if (-not $NoPause -and -not $Silent) { Read-Host "Cikmak icin Enter'a basin" }
    exit 0
}

if (-not (Test-Path $CiadpiExe) -or -not (Test-Path $SingboxExe) -or -not (Test-Path $SingboxCfg)) {
    if ($Silent) { exit 1 }
    Write-Info "[*] Tunel dosyalari eksik -> otomatik indiriliyor..." "Yellow"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "setup-standalone.ps1") -NoPause
}

$strat = "-r 1+s"
if (Test-Path $StrategyFile) {
    $saved = (Get-Content $StrategyFile -Raw).Trim()
    if ($saved) { $strat = $saved }
}

$listen8848 = Get-NetTCPConnection -LocalPort 8848 -State Listen -ErrorAction SilentlyContinue
$listen8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue

if (-not $listen8848) {
    Write-Info "[*] ciadpi baslatiliyor ($strat -p 8848)..." "Cyan"
    Start-Process -FilePath $CiadpiExe -ArgumentList "$strat -p 8848" -WorkingDirectory $ByedpiDir -WindowStyle Hidden
    Start-Sleep -Milliseconds 400
}

if (-not $listen8849) {
    Write-Info "[*] sing-box baslatiliyor (127.0.0.1:8849)..." "Cyan"
    Start-Process -FilePath $SingboxExe -ArgumentList "run -c `"$SingboxCfg`"" -WorkingDirectory $ByedpiDir -WindowStyle Hidden
    Start-Sleep -Milliseconds 400
}

$check8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue
if ($check8849) {
    Write-Info "[+] Tunel hazir! Discord, Roblox ve Roblox Studio kullanabilirsiniz." "Green"
} else {
    Write-Info "[!] Port 8849 dinlemiyor. 1-Kurulum.bat dosyasini calistirip tekrar deneyin." "Red"
}

if (-not $NoPause -and -not $Silent) { Read-Host "Cikmak icin Enter'a basin" }
