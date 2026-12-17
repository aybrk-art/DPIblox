#Requires -Version 5.1
param(
    [switch]$NoPause
)

$RootDir = Split-Path -Parent $PSScriptRoot
$LocalByedpiDir = Join-Path $RootDir "byedpi"

Write-Host "=== DPIblox Durum Kontrolu ===" -ForegroundColor Cyan

# 1. DPI tunel portlari ve mod tespiti
$p8848 = Get-NetTCPConnection -LocalPort 8848 -State Listen -ErrorAction SilentlyContinue
$p8849 = Get-NetTCPConnection -LocalPort 8849 -State Listen -ErrorAction SilentlyContinue

$modeLabel = "Bilinmiyor"
if ($p8849) {
    $sbProc = Get-Process -Id ($p8849 | Select-Object -First 1).OwningProcess -ErrorAction SilentlyContinue
    if ($sbProc -and $sbProc.Path) {
        if ($sbProc.Path.StartsWith($LocalByedpiDir, [System.StringComparison]::OrdinalIgnoreCase)) {
            $modeLabel = "DPIblox Bagimsiz Mod"
        } else {
            $modeLabel = "DPIscord ile Ortak Mod"
        }
    }
}

if ($p8848) { Write-Host "[OK]   ciadpi.exe (ByeDPI) dinliyor      : Port 8848" -ForegroundColor Green }
else        { Write-Host "[YOK]  ciadpi.exe calismiyor             : Port 8848" -ForegroundColor Red }

if ($p8849) { Write-Host "[OK]   sing-box.exe dinliyor             : 127.0.0.1:8849 ($modeLabel)" -ForegroundColor Green }
else        { Write-Host "[YOK]  sing-box.exe calismiyor           : 127.0.0.1:8849" -ForegroundColor Red }

# 2. ProxiFyre servisi
$svc = Get-Service -Name "ProxiFyreService" -ErrorAction SilentlyContinue
if ($svc) {
    if ($svc.Status -eq 'Running') {
        Write-Host "[OK]   ProxiFyreService                  : Calisiyor" -ForegroundColor Green
    } else {
        Write-Host "[PASIF] ProxiFyreService                 : $($svc.Status)" -ForegroundColor Yellow
    }
} else {
    Write-Host "[YOK]  ProxiFyreService kurulu degil (1-Kurulum.bat calistirin)" -ForegroundColor Yellow
}

# 3. GoodbyeDPI cakisma uyarisi
$gdpi = Get-Process -Name "goodbyedpi" -ErrorAction SilentlyContinue
if ($gdpi) {
    Write-Host "[UYARI] goodbyedpi.exe hala arka planda calisiyor!" -ForegroundColor Yellow
    Write-Host "        Kurulumu test ettikten sonra diger oyunlari etkilememesi icin kapatabilirsiniz." -ForegroundColor DarkYellow
} else {
    Write-Host "[OK]   goodbyedpi.exe                    : Kapali (cakisma yok)" -ForegroundColor Green
}

# 4. Tunel uzerinden Roblox erisim testi
if ($p8849) {
    Write-Host ""
    Write-Host "[*] 127.0.0.1:8849 uzerinden Roblox testi yapiliyor..." -ForegroundColor Cyan
    $r1 = & curl.exe -I -sS --socks5-hostname 127.0.0.1:8849 --connect-timeout 6 https://www.roblox.com/ 2>&1 | Select-Object -First 1
    $r2 = & curl.exe -I -sS --socks5-hostname 127.0.0.1:8849 --connect-timeout 6 https://apis.roblox.com/ 2>&1 | Select-Object -First 1
    Write-Host "    www.roblox.com  -> $r1" -ForegroundColor White
    Write-Host "    apis.roblox.com -> $r2" -ForegroundColor White
} else {
    Write-Host ""
    Write-Host "[!] Tunel calismiyor. 2-Tunel-Baslat-Discordsuz.bat veya 1-Kurulum.bat calistirin." -ForegroundColor Yellow
}

if (-not $NoPause) {
    Write-Host ""
    Read-Host "Cikmak icin Enter'a basin"
}
